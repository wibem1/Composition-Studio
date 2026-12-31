"""Isolated stdio and bridge integration. Never contacts a running REAPER."""
import json
from pathlib import Path
import runpy
import shutil
import subprocess
import sys
import tempfile
import time
import unittest
from unittest.mock import patch

SERVER=Path("Composition Studio MCP.py")
module=runpy.run_path(str(SERVER))
call=module["call"]


class ServerTest(unittest.TestCase):
    def setUp(self):
        temp=tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.tmp=Path(temp.name)
        self.root=self.tmp/"CompositionStudioBridge"
        (self.root/"results").mkdir(parents=True)
        (self.tmp/"CompositionStudioResults").mkdir()
        self.base=dict(session="session",projectId="p")
        self.tracks=[dict(trackGuid="t"+i,itemGuid="i"+i,midiItems=[dict(itemGuid="i"+i,notes=12)],
                          fxGuid="f"+i,instance="CS "+i,instanceId="r"+i,binding="stored",proposalId="proposal")
                     for i in ("1","2")]
        self.state=dict(self.base,protocol=1,phase=4,time=int(time.time()),status="idle",trackList=self.tracks,
                        regions={},mixCommands=["analyze_mix","optimize_mix"])
        self.save()

    def save(self):
        (self.root/"state.json").write_text(json.dumps(self.state))

    def test_stdio_composition(self):
        # Use the real Studio serializers, planner and offer path from our Lua test fixture.
        src=Path("tests/arrangement.lua").read_text().split("local q=decode(read_file")[0]
        src=src.replace("Codex Bridge.lua","./Codex Bridge.lua").replace("local poll=start()", "R.atexit=noop;local poll=start()").replace("plan,program) end", "plan,program,{}) end")
        src+='''print("ready");io.stdout:flush()
if io.read("*l") then poll(false);assert(w.pending and writes==0) end
'''
        lua=self.tmp/"host.lua"
        lua.write_text(src)
        host=subprocess.Popen(["lua",str(lua),str(self.tmp)],stdin=subprocess.PIPE,stdout=subprocess.PIPE,text=True)
        with host:
            self.assertEqual(host.stdout.readline().strip(),"ready")
            dest=self.tmp/"Scripts"/"Composition Studio"/SERVER
            dest.parent.mkdir(parents=True)
            shutil.copyfile(SERVER,dest)
            with subprocess.Popen([sys.executable,"-IB",str(dest)],stdin=subprocess.PIPE,stdout=subprocess.PIPE,text=True) as proc:
                def send(i,method,**params):
                    proc.stdin.write(json.dumps(dict(jsonrpc="2.0",id=i,method=method,params=params))+"\n")
                    proc.stdin.flush()
                def receive():
                    return json.loads(proc.stdout.readline())["result"]
                try:
                    send(1,"initialize",protocolVersion="2025-06-18")
                    self.assertEqual(receive()["protocolVersion"],"2025-06-18")
                    send(2,"tools/list")
                    tools={t["name"]:t for t in receive()["tools"]}
                    self.assertEqual(len(tools),18)
                    self.assertTrue(tools["cs_list_instruments"]["annotations"]["readOnlyHint"])
                    self.assertFalse(tools["cs_propose_instrument_setup"]["annotations"]["readOnlyHint"])
                    send(3,"tools/call",name="cs_get_project")
                    project=receive()["structuredContent"]
                    self.assertEqual(project["projectId"],"p")
                    self.assertEqual((project["phase"],project["serverVersion"]),(11,"11.0.0"))
                    self.assertIn("optimize_eq_selective",project["mixCommands"])
                    self.assertEqual(project["instrumentCommands"],["list_instruments","propose_instrument_setup"])
                    send(4,"tools/call",name="cs_submit_composition",arguments=dict(self.base,
                         composition=dict(bpm=100,title="Prüfung",tracks=[dict(name="Test",notes=[[0,1,60,80]])])))
                    for _ in range(100):
                        if (self.root/"request.json").exists():break
                        time.sleep(.01)
                    host.stdin.write("poll\n");host.stdin.flush()
                    response=receive()["structuredContent"]
                    self.assertEqual(response["status"],"ready")
                    self.assertEqual(host.wait(timeout=2),0)
                    send(5,"tools/call",name="cs_apply_proposal")
                    self.assertTrue(receive()["isError"])
                    send(6,"tools/call",name="cs_get_result",arguments={"requestId":response["requestId"]})
                    self.assertEqual(receive()["structuredContent"]["status"],"ready")
                finally:
                    proc.stdin.close()
                    if host.poll() is None:host.terminate()

    def test_rejections(self):
        for name,args in [("cs_get_result",dict(requestId="../file")),
                          ("cs_submit_composition",dict(self.base,composition=dict(bpm=100,tracks=[dict(name="T",notes=[[0,1,128,100]])]))),
                          ("cs_submit_arrangement",dict(self.base,mode="apply")),
                          ("cs_apply_proposal",{}),("cs_set_parameters",{})]:
            with self.assertRaises(ValueError):call(name,args,self.root)
        for key,value in [("session","wrong"),("projectId","wrong"),("time",0),("status","busy")]:
            old=self.state[key];self.state[key]=value;self.save()
            with self.assertRaises(ValueError):
                call("cs_submit_composition",dict(self.base,composition=dict(bpm=100,tracks=[dict(name="T",notes=[[0,1,60,80]])])),self.root)
            self.state[key]=old
        self.assertFalse((self.root/"request.json").exists())

    def send(self,name,**inputs):
        def simulate(_):
            path=self.root/"request.json"
            self.q=json.loads(path.read_text())
            self.assertEqual(self.q["command"],name)
            self.assertEqual(self.q["mode"],"proposal")
            path.unlink()
            rid=self.q["requestId"]
            (self.root/"results"/(rid+".json")).write_text(json.dumps(dict(status="ready",time=int(time.time()),requestId=rid,projectId="p")))
        with patch("time.sleep",simulate):
            r=call("cs_"+name,dict(self.base,**inputs),self.root)
        self.assertEqual(r["status"],"ready")
        return r["requestId"]

    def test_arrangement_and_repeat(self):
        args=dict(targets=[dict(itemGuid="i1",trackGuid="t1")],sections=[dict(name="A",startQN=0,endQN=8)])
        rid=self.send("submit_arrangement",**args)
        with self.assertRaises(ValueError):self.send("submit_arrangement",requestId=rid,**args)
        self.assertEqual(len(call("cs_list_results",{},self.root)["results"]),1)
        self.assertEqual(call("cs_list_tracks",dict(trackGuid="t2"),self.root)["tracks"][0]["totalTakeNotes"],12)
        (self.root/"request.json").write_text("busy")
        with self.assertRaises(ValueError):self.send("submit_arrangement",**args)
        self.assertEqual((self.root/"request.json").read_text(),"busy")

    def test_midi(self):
        item=dict(trackGuid="t1",itemGuid="i1")
        with self.assertRaises(ValueError):
            call("cs_read_midi",dict(self.base,**item),self.root)
        self.state.update(phase=6,midiCommands=["read_midi","edit_midi"],status="pending")
        self.save()
        def answer(_):
            path=self.root/"request.json"
            q=json.loads(path.read_text())
            self.assertEqual((q["command"],q["mode"]),("read_midi","read"))
            path.unlink()
            rid=q["requestId"]
            response=dict(status="read",projectId="p",requestId=rid,detail=dict(revision="r",notes={},controllers={}))
            (self.root/"results"/(rid+".json")).write_text(json.dumps(response))
        with patch("time.sleep",answer):
            d=call("cs_read_midi",dict(self.base,**item),self.root)["detail"]
        self.assertEqual(d["controllers"],[])
        target=dict(item,revision=d["revision"],changes=[dict(op="update",index=0,muted=False)])
        with self.assertRaises(ValueError): self.send("edit_midi",targets=[target])
        self.state.update(status="idle")
        self.save()
        self.send("edit_midi",targets=[target])
        for bad in [dict(op="insert"),dict(op="update",index=1),dict(op="delete",index=0,pitch=2),
                    dict(op="update",index=0,velocity=128),dict(op="apply",index=0)]:
            with self.assertRaises(ValueError):
                self.send("edit_midi",targets=[dict(target,changes=[bad])])

    def test_cc(self):
        target=dict(itemGuid="i1",trackGuid="t1",revision="r")
        insert=dict(op="insert",atQN=0,channel=2,controller=11,value=0)
        with self.assertRaises(ValueError):
            self.send("edit_cc",targets=[dict(target,changes=[insert])])
        self.state.update(phase=7,midiCommands=["read_midi","edit_midi","edit_cc"])
        self.save()
        self.send("edit_cc",targets=[dict(target,changes=[insert,dict(op="update",index=2,muted=False),
                                                        dict(op="delete",index=3)])])
        for bad in [dict(insert,controller=123),dict(insert,value=128),dict(insert,index=1),
                    dict(op="delete",index=1,value=0),dict(op="update",index=0,pitch=50),
                    dict(op="insert",value=10,controller=11,atQN=1)]:
            with self.assertRaises(ValueError):
                self.send("edit_cc",targets=[dict(target,changes=[bad])])

    def test_mix(self):
        targets=[{k:t[k] for k in ("trackGuid","fxGuid","instance","instanceId")} for t in self.tracks]
        with self.assertRaises(ValueError):self.send("propose_eq",targets=targets,startQN=0,endQN=32)
        self.state["phase"]=8
        self.state["mixCommands"].append("propose_eq")
        self.save()
        with self.assertRaises(ValueError):
            self.send("propose_eq",targets=[dict(t,protected=True) for t in targets],startQN=0,endQN=32)
        with self.assertRaises(ValueError):self.send("optimize_eq",targets=targets,startQN=0,endQN=32)
        self.state.update(phase=9)
        self.state["mixCommands"].append("optimize_eq")
        self.save()
        with self.assertRaises(ValueError):
            self.send("optimize_eq",targets=[dict(t,protected=True) for t in targets],startQN=0,endQN=32)
        with self.assertRaises(ValueError):self.send("optimize_eq_selective",targets=targets,startQN=0,endQN=32)
        self.state.update(phase=10)
        self.state["mixCommands"].append("optimize_eq_selective")
        self.save()
        with self.assertRaises(ValueError):
            self.send("optimize_eq_selective",targets=[dict(t,protected=True) for t in targets],startQN=0,endQN=32)
        for name in self.state["mixCommands"]:
            self.send(name,targets=targets,startQN=0,endQN=32)
        targets[0]["instanceId"]="wrong"
        with self.assertRaises(ValueError):self.send("optimize_mix",targets=targets,startQN=0,endQN=32)

    def test_revolt(self):
        args=dict(trackGuid="t1",itemGuid="i1",proposalId="proposal")
        self.tracks[0].update(eligible=True);self.save()
        with patch.dict(call.__globals__,inventory=lambda:[("CS 2","r2")]):
            self.send("ensure_instrument",**args)
            self.assertEqual(self.q["before"],["r2"])
        self.tracks[0].update(eligible=False,binding="awaiting_mcp");self.save()
        with patch.dict(call.__globals__,inventory=lambda:[("CS 2","r2"),("CS 1","r1")]):
            self.send("bind_instance",**args,fxGuid="f1",instance="CS 1",instanceId="r1")
            self.assertEqual(self.q["after"],["r2","r1"])
            with self.assertRaises(ValueError):
                self.send("bind_instance",**args,fxGuid="f1",instance="CS 1",instanceId="r9")


unittest.main()
