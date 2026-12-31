# drive.py <winbox|surface> <answer: y|n|empty> <outfile> : interactive install.ps1 under ssh -tt
import os, pty, sys, time, base64, select, tempfile
host, ans, out = sys.argv[1], sys.argv[2], sys.argv[3]
inner = r"& ([scriptblock]::Create((Get-Content C:\ist-s6-test\install.ps1 -Raw))) -SetupPath C:\ist-s6-test\ist-cli-setup.exe"
cmd = "Remove-Item Env:\\PSExecutionPolicyPreference -EA SilentlyContinue; & powershell.exe -NoProfile -Command '" + inner.replace("'", "''") + "'"
b64 = base64.b64encode(cmd.encode('utf-16-le')).decode()
rc = f'powershell -NoProfile -EncodedCommand {b64}'
env = dict(os.environ)
if host == 'winbox':
    ap = tempfile.mktemp(); open(ap, 'w').write('#!/bin/sh\necho admin\n'); os.chmod(ap, 0o700)
    env.update(SSH_ASKPASS=ap, SSH_ASKPASS_REQUIRE='force')
    argv = ['ssh', '-tt', '-p', '2222', '-o', 'StrictHostKeyChecking=no', '-o', 'UserKnownHostsFile=/dev/null', '-o', 'PreferredAuthentications=password', 'docker@localhost', rc]
else:
    argv = ['ssh', '-tt', '-o', 'BatchMode=yes', 'surface', rc]
pid, fd = pty.fork()
if pid == 0:
    os.execvpe('ssh', argv, env)
buf = b''; answered = False; t0 = time.time()
while time.time() - t0 < 1200:
    r, _, _ = select.select([fd], [], [], 1)
    if r:
        try: d = os.read(fd, 4096)
        except OSError: break
        if not d: break
        buf += d
        if not answered and b'[y/N]' in buf:
            time.sleep(1); os.write(fd, ({'y': b'y', 'n': b'n', 'empty': b''}[ans]) + b'\r'); answered = True
            buf += b'\n<<SENT ' + ans.encode() + b'>>\n'
open(out, 'wb').write(buf)
print('answered=', answered)
