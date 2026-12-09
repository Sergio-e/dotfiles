# Merge our TOML settings (first file, codex/config.toml) into an existing
# ~/.codex/config.toml (second file) without reformatting untouched lines,
# comments, multiline strings/arrays, or managed blocks (such as nono's
# `# >>> nono:... >>>` .. `# <<< nono:... <<<` or `# BEGIN ...` .. `# END ...`).
#
# Keys defined in our file overwrite matching unmanaged keys in the same
# section, or are inserted at the last unmanaged position in that section
# (never inside multiline values or managed blocks). Missing sections are
# appended at the end.

function trim(s) {
  sub(/^[[:space:]]+/, "", s)
  sub(/[[:space:]]+$/, "", s)
  return s
}

function hex_val(s,    i, n, ch, v, pos) {
  v = 0
  n = length(s)
  for (i = 1; i <= n; i++) {
    ch = tolower(substr(s, i, 1))
    pos = index("0123456789abcdef", ch)
    if (pos == 0) return -1
    v = v * 16 + (pos - 1)
  }
  return v
}

# Unescape TOML basic-string escapes when every escape resolves to an ASCII
# bare-key character, so `"\u0073andbox_mode"` matches `sandbox_mode`.
function decode_basic_key(inner,    i, n, ch, esc, code, out) {
  n = length(inner)
  i = 1
  out = ""
  while (i <= n) {
    ch = substr(inner, i, 1)
    if (ch != "\\") {
      out = out ch
      i++
      continue
    }
    if (i >= n) return ""
    esc = substr(inner, i + 1, 1)
    if (esc == "u" && i + 5 <= n) {
      code = hex_val(substr(inner, i + 2, 4))
      if (code < 32 || code > 126) return ""
      out = out sprintf("%c", code)
      i += 6
    } else if (esc == "U" && i + 9 <= n) {
      code = hex_val(substr(inner, i + 2, 8))
      if (code < 32 || code > 126) return ""
      out = out sprintf("%c", code)
      i += 10
    } else {
      return ""
    }
  }
  return out
}

# Normalize a TOML dotted key path (bare, basic-quoted, or literal-quoted
# segments) so equivalent keys like `"sandbox_mode"`, `"\u0073andbox_mode"`,
# `'sandbox_mode'`, and `sandbox_mode` or `[ features ]` and `[features]`
# compare equal.
function norm_key_path(raw,    s, i, n, ch, seg, inner, decoded, out) {
  s = trim(raw)
  n = length(s)
  i = 1
  out = ""
  while (i <= n) {
    while (i <= n && substr(s, i, 1) ~ /[[:space:]]/) i++
    if (i > n) break
    ch = substr(s, i, 1)
    if (ch == ".") {
      i++
      continue
    }
    if (ch == "\"") {
      seg = "\""
      i++
      while (i <= n) {
        ch = substr(s, i, 1)
        if (ch == "\\" && i < n) {
          seg = seg substr(s, i, 2)
          i += 2
        } else if (ch == "\"") {
          seg = seg "\""
          i++
          break
        } else {
          seg = seg ch
          i++
        }
      }
      inner = substr(seg, 2, length(seg) - 2)
      decoded = (index(inner, "\\") == 0) ? inner : decode_basic_key(inner)
      if (decoded != "" && decoded ~ /^[A-Za-z0-9_-]+$/) {
        seg = decoded
      }
    } else if (ch == "'") {
      seg = "'"
      i++
      while (i <= n && substr(s, i, 1) != "'") {
        seg = seg substr(s, i, 1)
        i++
      }
      if (i <= n) {
        seg = seg "'"
        i++
      }
      inner = substr(seg, 2, length(seg) - 2)
      if (inner ~ /^[A-Za-z0-9_-]+$/) {
        seg = inner
      }
    } else {
      seg = ""
      while (i <= n && substr(s, i, 1) !~ /[[:space:].]/) {
        seg = seg substr(s, i, 1)
        i++
      }
    }
    if (seg != "") {
      out = (out == "" ? seg : out "." seg)
    }
  }
  return out
}

# Parse and normalize a TOML section header (`[foo]` or `[[foo]]`), ignoring
# trailing comments and inner whitespace.
function parse_header(line,    s, i, n, ch, in_dq, in_sq, is_arr, close_pos, inner) {
  s = trim(line)
  is_arr = (substr(s, 1, 2) == "[[") ? 1 : 0
  n = length(s)
  in_dq = 0
  in_sq = 0
  close_pos = 0
  for (i = (is_arr ? 3 : 2); i <= n; i++) {
    ch = substr(s, i, 1)
    if (in_dq) {
      if (ch == "\\" && i < n) {
        i++
      } else if (ch == "\"") {
        in_dq = 0
      }
    } else if (in_sq) {
      if (ch == "'") in_sq = 0
    } else if (ch == "\"") {
      in_dq = 1
    } else if (ch == "'") {
      in_sq = 1
    } else if (ch == "#") {
      break
    } else if (is_arr && substr(s, i, 2) == "]]") {
      close_pos = i
      break
    } else if (!is_arr && ch == "]") {
      close_pos = i
      break
    }
  }
  if (close_pos == 0) return s
  inner = substr(s, (is_arr ? 3 : 2), close_pos - (is_arr ? 3 : 2))
  inner = norm_key_path(inner)
  return is_arr ? "[[" inner "]]" : "[" inner "]"
}

# Find the position of the `=` separating key and value on a TOML assignment
# line, or 0 if the line is not a key = value assignment.
function find_eq(line,    i, n, ch, in_dq, in_sq) {
  n = length(line)
  in_dq = 0
  in_sq = 0
  for (i = 1; i <= n; i++) {
    ch = substr(line, i, 1)
    if (in_dq) {
      if (ch == "\\" && i < n) {
        i++
      } else if (ch == "\"") {
        in_dq = 0
      }
    } else if (in_sq) {
      if (ch == "'") in_sq = 0
    } else if (ch == "\"") {
      in_dq = 1
    } else if (ch == "'") {
      in_sq = 1
    } else if (ch == "#") {
      return 0
    } else if (ch == "=") {
      return i
    }
  }
  return 0
}

function parse_key(line,    eq, raw_k) {
  eq = find_eq(line)
  if (eq <= 1) return ""
  raw_k = trim(substr(line, 1, eq - 1))
  if (raw_k == "") return ""
  return norm_key_path(raw_k)
}

function parse_rhs(line,    eq) {
  eq = find_eq(line)
  if (eq <= 0) return ""
  return substr(line, eq + 1)
}

# Scan a line (or RHS) updating global multiline state:
#   st_quote ("", "\"\"\"", "'''"), st_bracket (depth of []), st_brace (depth of {}).
function scan_toml(s,    i, n, ch, q) {
  n = length(s)
  i = 1
  while (i <= n) {
    if (st_quote == "") {
      ch = substr(s, i, 1)
      if (ch == "#") {
        break
      } else if (substr(s, i, 3) == "\"\"\"") {
        st_quote = "\"\"\""
        i += 3
      } else if (substr(s, i, 3) == "'''") {
        st_quote = "'''"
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
      } else if (ch == "[") {
        st_bracket++
        i++
      } else if (ch == "]") {
        if (st_bracket > 0) st_bracket--
        i++
      } else if (ch == "{") {
        st_brace++
        i++
      } else if (ch == "}") {
        if (st_brace > 0) st_brace--
        i++
      } else {
        i++
      }
    } else if (st_quote == "\"\"\"") {
      ch = substr(s, i, 1)
      if (ch == "\\") {
        i += 2
      } else if (substr(s, i, 3) == "\"\"\"") {
        while (substr(s, i, 4) == "\"\"\"\"") i++
        st_quote = ""
        i += 3
      } else {
        i++
      }
    } else if (st_quote == "'''") {
      if (substr(s, i, 3) == "'''") {
        while (substr(s, i, 4) == "''''") i++
        st_quote = ""
        i += 3
      } else {
        i++
      }
    }
  }
}

function in_multiline() {
  return (st_quote != "" || st_bracket > 0 || st_brace > 0)
}

# Managed-block open/close marker kind: "chev" (# >>> ... / # <<< ...) or
# "begin" (# BEGIN ... / # END ...), or "" if not a marker.
function begin_marker_kind(line) {
  if (line ~ /^[[:space:]]*#[[:space:]]*>>>[[:space:]]/) return "chev"
  if (line ~ /^[[:space:]]*#[[:space:]]*BEGIN[[:space:]]/) return "begin"
  return ""
}

function end_marker_kind(line) {
  if (line ~ /^[[:space:]]*#[[:space:]]*<<<[[:space:]]/) return "chev"
  if (line ~ /^[[:space:]]*#[[:space:]]*END[[:space:]]/) return "begin"
  return ""
}

function add_section(sec) {
  if (!(sec in has_sec)) {
    has_sec[sec] = 1
    sections[++nsec] = sec
  }
}

function has_missing(sec,    i, n, k) {
  n = sec_nkeys[sec] + 0
  for (i = 1; i <= n; i++) {
    k = sec_keys[sec, i]
    if (!((sec, k) in present) && !((sec, k) in emitted)) {
      return 1
    }
  }
  return 0
}

function emit_missing(sec,    i, n, k, added) {
  added = 0
  n = sec_nkeys[sec] + 0
  for (i = 1; i <= n; i++) {
    k = sec_keys[sec, i]
    if (!((sec, k) in present) && !((sec, k) in emitted)) {
      print ours_line[sec, k]
      emitted[sec, k] = 1
      wrote_any = 1
      last_was_blank = 0
      added = 1
    }
  }
  return added
}

# Pass 1: read our desired settings from codex/config.toml.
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

# Pass 2: buffer the existing config.toml so we can identify multiline values,
# managed blocks, and safe insertion points before emitting.
{
  lines[++nlines] = $0
}

END {
  # Pass 2a: classify lines with TOML multiline awareness first so markers
  # inside multiline strings are never treated as managed blocks.
  cur_sec = ""
  st_quote = ""
  st_bracket = 0
  st_brace = 0
  active_stmt = 0
  sec_exists[""] = 1

  for (i = 1; i <= nlines; i++) {
    l = lines[i]
    line_sec[i] = cur_sec

    if (in_multiline()) {
      line_kind[i] = "cont"
      if (active_stmt > 0) stmt_end[active_stmt] = i
      scan_toml(l)
      if (!in_multiline()) active_stmt = 0
      continue
    }

    if (l ~ /^[[:space:]]*$/) {
      line_kind[i] = "blank"
      continue
    }

    if (l ~ /^[[:space:]]*#/) {
      line_kind[i] = "comment"
      continue
    }

    if (l ~ /^[[:space:]]*\[/) {
      line_kind[i] = "header"
      cur_sec = parse_header(l)
      line_sec[i] = cur_sec
      sec_exists[cur_sec] = 1
      continue
    }

    k = parse_key(l)
    if (k != "") {
      line_kind[i] = "kv"
      line_key[i] = k
      stmt_end[i] = i
      present[cur_sec, k] = 1
      scan_toml(parse_rhs(l))
      if (in_multiline()) active_stmt = i
      continue
    }

    line_kind[i] = "other"
    stmt_end[i] = i
    scan_toml(l)
    if (in_multiline()) active_stmt = i
  }

  # Pass 2b: mark balanced managed blocks (`# >>> ...` / `# <<< ...` and
  # `# BEGIN ...` / `# END ...`) only on top-level comment lines. Maintain
  # independent stacks per marker kind and mark each matched pair immediately
  # so an unclosed comment marker cannot remove protection from a later block.
  for (i = 1; i <= nlines; i++) {
    if (line_kind[i] != "comment") continue
    bk = begin_marker_kind(lines[i])
    ek = end_marker_kind(lines[i])
    if (bk != "") {
      stack_depth[bk]++
      begin_stack[bk, stack_depth[bk]] = i
    } else if (ek != "" && stack_depth[ek] > 0) {
      start_i = begin_stack[ek, stack_depth[ek]]
      stack_depth[ek]--
      for (j = start_i; j <= i; j++) {
        managed[j] = 1
      }
    }
  }

  # Pass 2c: compute the last unmanaged insertion line for each section.
  insert_after[""] = 0
  for (i = 1; i <= nlines; i++) {
    if (managed[i]) continue
    sec = line_sec[i]
    if (line_kind[i] == "header") {
      insert_after[sec] = i
    } else if (line_kind[i] == "kv" || line_kind[i] == "other") {
      end_i = stmt_end[i]
      if (!managed[end_i]) {
        insert_after[sec] = end_i
      }
    }
  }

  # For each existing section that still needs missing keys, decide which line
  # triggers its insertion (0 means before line 1).
  for (s_idx = 1; s_idx <= nsec; s_idx++) {
    sec = sections[s_idx]
    if ((sec in sec_exists) && has_missing(sec) && (sec in insert_after)) {
      pos = insert_after[sec]
      insert_sec_count[pos]++
      insert_sec_at[pos, insert_sec_count[pos]] = sec
    }
  }

  wrote_any = 0
  last_was_blank = 0

  # Emit root keys that belong at position 0 (before line 1).
  if (insert_sec_count[0] > 0) {
    for (m = 1; m <= insert_sec_count[0]; m++) {
      emit_missing(insert_sec_at[0, m])
    }
    if (nlines > 0 && line_kind[1] != "blank") {
      print ""
      last_was_blank = 1
    }
  }

  # Emit buffered lines, updating unmanaged matching keys in place and
  # injecting missing keys at their safe insertion points.
  i = 1
  while (i <= nlines) {
    sec = line_sec[i]
    end_i = i

    if (line_kind[i] == "kv" && !managed[i] && ((sec, line_key[i]) in ours_line)) {
      k = line_key[i]
      end_i = stmt_end[i]
      if (!((sec, k) in emitted)) {
        print ours_line[sec, k]
        emitted[sec, k] = 1
        wrote_any = 1
        last_was_blank = 0
      }
    } else {
      print lines[i]
      wrote_any = 1
      last_was_blank = (line_kind[i] == "blank") ? 1 : 0
    }

    # Check whether any section's missing keys attach to end_i.
    if (insert_sec_count[end_i] > 0) {
      for (m = 1; m <= insert_sec_count[end_i]; m++) {
        emit_missing(insert_sec_at[end_i, m])
      }
      if (end_i < nlines && line_kind[end_i + 1] == "header") {
        print ""
        last_was_blank = 1
      }
    }

    i = end_i + 1
  }

  # Append any sections that did not exist yet (or had no safe insertion point).
  for (s_idx = 1; s_idx <= nsec; s_idx++) {
    sec = sections[s_idx]
    if (sec == "") continue
    if (has_missing(sec)) {
      if (wrote_any && !last_was_blank) {
        print ""
      }
      print sec
      wrote_any = 1
      last_was_blank = 0
      emit_missing(sec)
    }
  }
}
