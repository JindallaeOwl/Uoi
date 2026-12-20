# Godot를 창 없이 실행한다 (점검 이미지를 찍을 때 화면에 창이 뜨지 않고 포커스도 뺏지 않게).
# 사용 (PowerShell에서 바로. Git Bash를 거치면 res:// 경로가 깨져 멈춘다):
#   . tools/run_hidden.ps1; Run-Godot "<Godot 인자>" [-Timeout 초]
function Run-Godot([string]$GodotArgs, [int]$Timeout = 120) {
	$exe = 'D:\Download\Godot\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64.exe'
	$log = Join-Path $env:TEMP 'uoi_godot.log'
	$p = Start-Process $exe -ArgumentList "--log-file `"$log`" $GodotArgs" -WorkingDirectory 'D:\Owl\Uoi' -WindowStyle Hidden -PassThru
	$null = $p.Handle
	if (-not $p.WaitForExit($Timeout * 1000)) { Stop-Process -Id $p.Id -Force; '시간 초과' }
	Get-Content $log -Encoding UTF8 | Select-String '\||ERROR|saved|at:|결과|FAIL' | Select-Object -First 40 | ForEach-Object Line
	if ($p.ExitCode) { "종료 코드 $($p.ExitCode)" }
}
