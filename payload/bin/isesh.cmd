@echo off
setlocal
rem isesh entrypoint shim — runs the bundled portable node against the assembled @ist/sesh CLI.
"%~dp0..\node\node.exe" "%~dp0..\app\node_modules\@ist\sesh\dist\cli.js" %*
