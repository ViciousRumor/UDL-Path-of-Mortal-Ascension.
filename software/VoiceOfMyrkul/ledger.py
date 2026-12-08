import sqlite3
from contextlib import closing
from datetime import datetime, timezone

class Ledger:
    def __init__(self, path):
        self.path = path
        with closing(self.connect()) as c, c:
            c.executescript("""
            CREATE TABLE IF NOT EXISTS assignments(
              id INTEGER PRIMARY KEY, guild TEXT NOT NULL, member TEXT NOT NULL,
              issuer TEXT NOT NULL, quest TEXT NOT NULL, objectives TEXT NOT NULL,
              favor INTEGER NOT NULL CHECK(favor>=0), state TEXT NOT NULL DEFAULT 'assigned',
              evidence TEXT, reviewer TEXT, reason TEXT);
            CREATE TABLE IF NOT EXISTS awards(
              assignment INTEGER PRIMARY KEY REFERENCES assignments(id),
              guild TEXT NOT NULL, member TEXT NOT NULL, favor INTEGER NOT NULL CHECK(favor>=0));
            CREATE TABLE IF NOT EXISTS audit(
              id INTEGER PRIMARY KEY, guild TEXT NOT NULL, actor TEXT NOT NULL,
              assignment INTEGER, action TEXT NOT NULL, stamp TEXT NOT NULL, detail TEXT NOT NULL);
            """)
    def connect(self):
        c=sqlite3.connect(self.path, timeout=10)
        c.row_factory=sqlite3.Row
        c.execute("PRAGMA foreign_keys=ON")
        return c
    def audit(self,c,guild,actor,aid,action,detail):
        c.execute("INSERT INTO audit(guild,actor,assignment,action,stamp,detail) VALUES(?,?,?,?,?,?)",
                  (guild,actor,aid,action,datetime.now(timezone.utc).isoformat(),detail))
    def assign(self,guild,actor,member,quest,objectives,favor):
        if not 0<=favor<=100 or not objectives.strip() or not quest.strip():
            raise ValueError("Invalid assignment")
        if actor==member: raise ValueError("No self-assignment")
        with closing(self.connect()) as c,c:
            aid=c.execute("INSERT INTO assignments(guild,member,issuer,quest,objectives,favor) VALUES(?,?,?,?,?,?)",
                          (guild,member,actor,quest,objectives,favor)).lastrowid
            self.audit(c,guild,actor,aid,"assign",quest)
            return aid
    def submit(self,guild,actor,aid,evidence):
        if not evidence.strip(): raise ValueError("Evidence reference required")
        with closing(self.connect()) as c,c:
            r=c.execute("UPDATE assignments SET evidence=?,state='submitted' WHERE guild=? AND id=? AND member=? AND state IN ('assigned','more_proof')",
                        (evidence,guild,aid,actor))
            if r.rowcount!=1: raise ValueError("Assignment unavailable")
            self.audit(c,guild,actor,aid,"submit","Evidence reference recorded")
    def review(self,guild,actor,aid,outcome,reason):
        if outcome not in ("approved","rejected","more_proof") or not reason.strip():
            raise ValueError("Invalid review")
        with closing(self.connect()) as c,c:
            c.execute("BEGIN IMMEDIATE")
            a=c.execute("SELECT * FROM assignments WHERE guild=? AND id=?",(guild,aid)).fetchone()
            if not a or a["state"]!="submitted" or a["member"]==actor:
                raise ValueError("Review unavailable")
            if outcome=="approved":
                # Alpha intentionally blocks all official Favor issuance.
                raise ValueError("Official approval disabled pending policy and multi-review implementation")
            c.execute("UPDATE assignments SET state=?,reviewer=?,reason=? WHERE id=?",(outcome,actor,reason,aid))
            self.audit(c,guild,actor,aid,outcome,reason)
    def balance(self,guild,member):
        with closing(self.connect()) as c:
            return c.execute("SELECT COALESCE(SUM(favor),0) FROM awards WHERE guild=? AND member=?",(guild,member)).fetchone()[0]
