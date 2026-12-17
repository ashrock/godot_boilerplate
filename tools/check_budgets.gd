# File: tools/check_budgets.gd
# DOCU: Prints BudgetCheck's report and exits 1 if anything FAILs (ci/export.sh runs it before exporting).
#   godot --headless --path . -s tools/check_budgets.gd
# Last Updated At: 2026-11-13
# @author Tenkai
extends SceneTree

func _initialize() -> void:
	var report := BudgetCheck.run()
	for f in report.fails:
		print("FAIL " + f)
	for w in report.warns:
		print("WARN " + w)
	for a in report.accepted:
		print("ACCEPTED " + a)
	print("budgets: %d failed, %d warnings (docs/RENDERING.md)" % [report.fails.size(), report.warns.size()])
	quit(1 if report.fails.size() > 0 else 0)
