@echo off
rem 双击 = 打通并打开 GitHub。带参数则透传，例如:  通途.bat hf
rem 写 hosts 需管理员：右键『以管理员身份运行』最稳；auto 模式写不进会自动退代理/镜像。
echo 提示: 写 hosts 需管理员权限（右键『以管理员身份运行』最稳），写不进会自动退代理/镜像。
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tonglu.ps1" %*
if errorlevel 1 pause