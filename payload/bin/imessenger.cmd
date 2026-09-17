@echo off
setlocal
rem imessenger entrypoint shim — runs the bundled portable node against the assembled @ist/messenger-cli CLI.
"%~dp0..\node\node.exe" "%~dp0..\app\node_modules\@ist\messenger-cli\dist\cli.js" %*
