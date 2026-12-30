# set.py key value : changes one setting in the cozy skin
import json, os, sys

path = os.path.expanduser("~/.config/arkeko/skins/cozy-warmth/skin.json")
theme = json.load(open(path))
theme[sys.argv[1]] = json.loads(sys.argv[2])
open(path, "w").write(json.dumps(theme, indent=2))
