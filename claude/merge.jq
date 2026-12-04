# Merge our settings ($ours[0]) into the existing ~/.claude/settings.json.
#
# First drop what we retired ($retired[0], claude/retired.json): it has the
# same shape as settings.json, and only an exact match goes, so local
# changes stay. Then merge: objects merge key by key, arrays gain only the
# entries they lack (so hooks that Herdr or Rex installed stay), and our
# scalars win.
def drop($a; $r):
  if ($a | type) == "object" and ($r | type) == "object" then
    reduce ($r | keys_unsorted[]) as $k ($a;
      if has($k) | not then .
      elif ([$a[$k], $r[$k]] | map(type) | unique | . == ["object"] or . == ["array"])
        then .[$k] = drop($a[$k]; $r[$k])
      elif $a[$k] == $r[$k] then del(.[$k])
      else . end)
  elif ($a | type) == "array" and ($r | type) == "array" then
    [$a[] | select(IN($r[]) | not)]
  else $a
  end;

def merge($a; $b):
  if ($a | type) == "object" and ($b | type) == "object" then
    reduce ($b | keys_unsorted[]) as $k ($a; .[$k] = merge($a[$k]; $b[$k]))
  elif ($a | type) == "array" and ($b | type) == "array" then
    $a + [$b[] | select(. as $x | $a | index([$x]) | not)]
  elif $b == null then $a
  else $b
  end;

merge(drop(.; $retired[0]); $ours[0])
