# Merge our TOML settings (first file, codex/config.toml) into an existing
# ~/.codex/config.toml (second file) without reformatting untouched lines,
# comments, multiline strings, or managed blocks (such as nono's).
#
# Keys defined in our file overwrite matching keys in the same section, or are
# inserted at the end of that section. Sections that do not exist yet are
# appended at the end.

function trim(s) {
  sub(/^[[:space:]]+/, "", s)
  sub(/[[:space:]]+$/, "", s)
  return s
}

# Track multiline string state (""", ''', or "") across lines so lines inside a
# multiline string are never treated as section headers or keys.
function update_ml(s, state,    i, n, ch, q) {
  n = length(s)
  i = 1
  while (i <= n) {
    if (state == "") {
      ch = substr(s, i, 1)
      if (ch == "#") {
        break
      } else if (substr(s, i, 3) == "\"\"\"") {
        state = "\"\"\""
        i += 3
      } else if (substr(s, i, 3) == "'''") {
        state = "'''"
        i += 3
      } else if (ch == "\"") {
        i++
        while (i <= n) {
          q = substr(s, i, 1)
          if (q == "\\") {
            i += 2
          } else if (q == "\"") {
            i++
            break
          } else {
            i++
          }
        }
      } else if (ch == "'") {
        i++
        while (i <= n && substr(s, i, 1) != "'") i++
        i++
      } else {
        i++
      }
    } else if (state == "\"\"\"") {
      ch = substr(s, i, 1)
      if (ch == "\\") {
        i += 2
      } else if (substr(s, i, 3) == "\"\"\"") {
        while (substr(s, i, 4) == "\"\"\"\"") i++
        state = ""
        i += 3
      } else {
        i++
      }
    } else if (state == "'''") {
      if (substr(s, i, 3) == "'''") {
        while (substr(s, i, 4) == "''''") i++
        state = ""
        i += 3
      } else {
        i++
      }
    }
  }
  return state
}

function add_section(sec) {
  if (!(sec in has_sec)) {
    has_sec[sec] = 1
    sections[++nsec] = sec
  }
}

function flush_blanks() {
  while (blanks > 0) {
    print ""
    blanks--
  }
}

function flush_missing(sec,    i, n, k, added) {
  added = 0
  n = sec_nkeys[sec] + 0
  for (i = 1; i <= n; i++) {
    k = sec_keys[sec, i]
    if (!((sec, k) in emitted)) {
      print ours_line[sec, k]
      emitted[sec, k] = 1
      wrote_any = 1
      added = 1
    }
  }
  return added
}

# Parse a section header line ([foo] or [[foo]]), ignoring any trailing comment.
function parse_header(line,    h) {
  h = trim(line)
  sub(/\][[:space:]]*(#.*)?$/, "]", h)
  return h
}

# Extract the TOML key from a `key = value` line, or "" if not an assignment.
function parse_key(line,    s, k) {
  s = line
  sub(/^[[:space:]]+/, "", s)
  if (match(s, /^("([^"\\]|\\.)*"|'[^']*'|[A-Za-z0-9_.-]+)[[:space:]]*=/)) {
    k = substr(s, 1, RLENGTH - 1)
    return trim(k)
  }
  return ""
}

# Extract the RHS after the first `=` of a matched key assignment.
function parse_rhs(line,    s) {
  s = line
  sub(/^[[:space:]]+/, "", s)
  if (match(s, /^("([^"\\]|\\.)*"|'[^']*'|[A-Za-z0-9_.-]+)[[:space:]]*=/)) {
    return substr(s, RLENGTH + 1)
  }
  return ""
}

# Pass 1: read our desired settings from the first input file.
NR == FNR {
  line = trim($0)
  if (line == "" || substr(line, 1, 1) == "#") next
  if (substr(line, 1, 1) == "[") {
    our_sec = parse_header(line)
    add_section(our_sec)
    next
  }
  k = parse_key(line)
  if (k != "") {
    add_section(our_sec)
    if (!((our_sec, k) in ours_line)) {
      sec_keys[our_sec, ++sec_nkeys[our_sec]] = k
    }
    ours_line[our_sec, k] = line
  }
  next
}

# Pass 2: stream the existing config.toml, updating/inserting our keys in place.
{
  if (in_ml != "") {
    if (skip_ml != "") {
      in_ml = update_ml($0, in_ml)
      if (in_ml == "") skip_ml = ""
      next
    }
    flush_blanks()
    print $0
    wrote_any = 1
    in_ml = update_ml($0, in_ml)
    next
  }

  if ($0 ~ /^[[:space:]]*$/) {
    blanks++
    next
  }

  if ($0 ~ /^[[:space:]]*\[/) {
    added = flush_missing(cur_sec)
    if (added && blanks == 0) print ""
    flush_blanks()
    print $0
    wrote_any = 1
    cur_sec = parse_header($0)
    next
  }

  if ($0 ~ /^[[:space:]]*#/) {
    flush_blanks()
    print $0
    wrote_any = 1
    next
  }

  k = parse_key($0)
  if (k != "" && ((cur_sec, k) in ours_line)) {
    flush_blanks()
    print ours_line[cur_sec, k]
    wrote_any = 1
    emitted[cur_sec, k] = 1
    in_ml = update_ml(parse_rhs($0), "")
    if (in_ml != "") skip_ml = in_ml
    next
  }

  flush_blanks()
  print $0
  wrote_any = 1
  in_ml = update_ml($0, "")
}

END {
  flush_missing(cur_sec)
  for (i = 1; i <= nsec; i++) {
    sec = sections[i]
    if (sec == "") continue
    # Check if any key in this section still needs to be appended.
    need = 0
    n = sec_nkeys[sec] + 0
    for (j = 1; j <= n; j++) {
      if (!((sec, sec_keys[sec, j]) in emitted)) {
        need = 1
        break
      }
    }
    if (need) {
      if (wrote_any) {
        if (blanks > 0) flush_blanks()
        else print ""
      }
      print sec
      wrote_any = 1
      flush_missing(sec)
    }
  }
  flush_blanks()
}
