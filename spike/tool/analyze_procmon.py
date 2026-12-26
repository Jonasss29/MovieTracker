"""Lists changes outside the portable folder from the filtered Process Monitor CSV."""
import collections, csv, re, sys

folder = sys.argv[1]
modes = dict(line.split() for line in open(folder + "/pids.txt", encoding="utf-8-sig"))
changes = collections.defaultdict(collections.Counter)
others = collections.Counter()
for row in csv.DictReader(open(folder + "/own.csv", encoding="utf-8-sig", errors="replace")):
    op, path, detail = row["Operation"], row["Path"], row.get("Detail", "")
    if row["Result"] != "SUCCESS":
        continue
    created = op == "CreateFile" and re.search(r"OpenResult: (Created|Overwritten|Superseded)", detail)
    # Memory-mapped writes never show up as WriteFile, so report every handle
    # that was opened for writing as well.
    access = re.search(r"Desired Access: (.*?), Disposition", detail)
    created = created or (access and re.search(r"Generic (Read/)?Write|Generic All|Write Data|Append Data|(^|, )Delete", access[1]))
    changed = op in ("WriteFile", "SetRenameInformationFile", "SetDispositionInformationFile",
                     "SetDispositionInformationEx", "SetEndOfFileInformationFile", "RegSetValue",
                     "RegCreateKey", "RegDeleteValue", "RegDeleteKey")
    if op == "RegCreateKey" and "REG_OPENED_EXISTING_KEY" in detail:
        continue
    if not (created or changed):
        continue
    if row["Process Name"].lower() != "movietracker_spike.exe":
        others[(row["Process Name"], op, path)] += 1
        continue
    if "\\.test-artifacts\\phase-1\\win\\" in path.lower():
        continue
    if path.startswith("C:\\$"):  # NTFS journal, caused by our writes inside
        continue
    path = re.sub(r"C:\\Users\\[^\\]+", "%USERPROFILE%", path)
    changes[modes.get(row["PID"], row["PID"])][(op, path)] += 1
for mode, counter in changes.items():
    print(f"== redirect={mode}")
    for (op, path), count in sorted(counter.items(), key=lambda x: x[0][1]):
        print(f"  {count:4} {op:30} {path}")
print("== other processes, path contains our exe name")
for (name, op, path), count in others.most_common(20):
    print(f"  {count:4} {name} {op} {path}")
