"""Flies through a fake city with the built script, no GTA needed: run.py <luau.exe>     (luau.exe: github.com/luau-lang/luau/releases)"""
import os,re,subprocess,sys,tempfile
H=os.path.dirname(os.path.abspath(__file__)); rd=lambda p:open(p,encoding='utf-8').read(); bad=0
with tempfile.TemporaryDirectory() as o:
    subprocess.run([sys.executable,os.path.join(H,'..','script','build.py'),o],check=True); w=rd(os.path.join(o,'web_swing.luau'))
    for n in ('street','car'):
        p=os.path.join(o,n+'_test.luau'); open(p,'w',encoding='utf-8').write(rd(os.path.join(H,n+'.luau')).replace('--SCRIPT--',w)); r=subprocess.run([sys.argv[1],p],capture_output=True,text=True,encoding='utf-8'); t=r.stdout+r.stderr
        print('==',n,'ok' if r.returncode==0 else 'FAILED'); bad|=r.returncode
        print('\n'.join(l for l in t.split('\n') if re.match(r'travelled|hold \(|  at rest|taps|water|ladder|landing|hammering|skydive|parachute|web end|\S*luau:',l)))
sys.exit(bool(bad))
