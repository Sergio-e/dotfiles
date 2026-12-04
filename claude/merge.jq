# Merge our settings ($ours[0]) into the existing ~/.claude/settings.json:
# objects merge key by key, arrays gain only the entries they lack (so hooks
# that Herdr or Rex installed stay), and our scalars win.
def merge($a; $b):
  if ($a | type) == "object" and ($b | type) == "object" then
    reduce ($b | keys_unsorted[]) as $k ($a; .[$k] = merge($a[$k]; $b[$k]))
  elif ($a | type) == "array" and ($b | type) == "array" then
    $a + [$b[] | select(. as $x | $a | index([$x]) | not)]
  elif $b == null then $a
  else $b
  end;
merge(.; $ours[0])
