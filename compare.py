"""Read final ORFS measurements for this pinned ASAP7 experiment."""
import json
import sys
from pathlib import Path

root = Path(__file__).parent / "runs/logs/asap7/gcd"
print("run          setup_ps  hold_ps  setup_TNS  hold_TNS  leakage_nW  total_uW  router_DRC")
for name in ["baseline", *sys.argv[1:]]:
    folder = root / name
    try:
        finish = json.loads((folder / "6_report.json").read_text())
        route = json.loads((folder / "5_2_route.json").read_text())
    except FileNotFoundError:
        sys.exit(f"Missing reports for {name}. Run ./run.sh {name} to finish first.")
    timing = [finish["finish__timing__" + field] for field in
              ("setup__ws", "hold__ws", "setup__tns", "hold__tns")]
    leak = finish["finish__power__leakage__total"] * 1e9
    total = finish["finish__power__total"] * 1e6
    drc = route["detailedroute__route__drc_errors"]
    print(f"{name:12}", " ".join(f"{v:8.2f}" for v in timing),
          f"{leak:13.4f} {total:10.3f} {drc:8}")
