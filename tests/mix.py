from pathlib import Path
import tempfile, runpy, json, copy, unittest

mod=runpy.run_path("Codex Mix.py")
run=mod["run"]
track={"instance":"CS Test","instanceId":"r.1","protected":False,"rmsDb":-23}
report={"tracks":{"a":track,"b":dict(track,instance="B",instanceId="r.2")},
        "cuts":[{"id":"b","hz":63,"gain_db":-1},{"id":"a","hz":1000,"gain_db":-2}]}
patch={"global":{"volume":-5},"filter":{"1":{"freq":1800,"type":"lp12"}},"fx":{"reverb":{"mix":12}}}

class Fake:
    def __init__(self):
        self.data=copy.deepcopy(patch)
        self.writes=[]
    def sound(self,t):
        return copy.deepcopy(self.data)
    def set(self,t,values):
        self.writes.append((t["instance"],values))
        self.data["global"]["volume"]=values["volume"]
        self.data["filter"]["1"]["freq"]=values["flt1freq"]
        self.data["fx"]["reverb"]["mix"]=values["rvbMix"]
    def close(self): pass

class Test(unittest.TestCase):
    def simulate(self,mode):
        mcp=Fake()
        with tempfile.TemporaryDirectory() as d:
            stem=Path(d)/("a"*32)
            def signal(key):
                stem.with_suffix("."+key).write_text("{}")
            stem.with_suffix(".input").write_text(json.dumps(report))
            def respond(delay):
                if stem.with_suffix(".changed").exists():
                    signal("keep" if mode=="keep" else "abort")
                elif mode=="discard":signal("abort")
                else:
                    if mode=="race":mcp.data["global"]["volume"]=-9
                    signal("approve")
            import unittest.mock as mock
            with mock.patch.dict(run.__globals__,Revolt=lambda:mcp),mock.patch("time.sleep",respond):
                run(stem)
            return json.loads(stem.with_suffix(".done").read_text())["status"],mcp
    def test_keep(self):
        status,m=self.simulate("keep")
        self.assertEqual(status,"applied")
        self.assertEqual(m.writes,[("CS Test",{"volume":-6,"rvbMix":10,"flt1freq":1638})])
    def test_abort(self):
        status,m=self.simulate("abort")
        self.assertEqual((status,m.data),("restored",patch))
    def test_race(self):
        status,m=self.simulate("race")
        self.assertEqual((status,m.writes),("failed",[]))
    def test_discard(self):
        status,m=self.simulate("discard")
        self.assertEqual((status,m.writes),("discarded",[]))
    def test_protection(self):
        x=copy.deepcopy(report)
        x["tracks"]["a"]["protected"]=True
        self.assertEqual(mod["propose"](Fake(),x)[0]["id"],"b")
    def test_stale(self):
        m=mod["Revolt"].__new__(mod["Revolt"])
        m.inventory=lambda:[("CS Test","r.111")]
        with self.assertRaises(ValueError):m.sound(track)

unittest.main()
