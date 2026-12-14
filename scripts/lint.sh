#!/usr/bin/env bash
# Lint a HackMD technical article against the hackmd-article skill rules.
# Usage: scripts/lint.sh <article.md>
# Exit 0 when only [ok]/[warn] lines are printed, 1 on any [ERR], 2 on usage error.
set -euo pipefail

file="${1:-}"
if [[ -z "$file" || ! -f "$file" ]]; then
  echo "usage: $0 <article.md>" >&2
  exit 2
fi

errors=0
err()  { echo "[ERR]  $*"; errors=$((errors + 1)); }
warn() { echo "[warn] $*"; }
ok()   { echo "[ok]   $*"; }
show() { sed 's/^/         /'; }

dir="$(dirname "$file")"
prose="$(mktemp)"
mermaid_tmp="$(mktemp)"
trap 'rm -f "$prose" "$mermaid_tmp"' EXIT

# Blank out lines inside ``` code fences while preserving line numbers.
awk '/^```/ { infence = !infence; print ""; next } infence { print ""; next } { print }' "$file" > "$prose"

# 1. YAML frontmatter at top with title: 'Note: ...' and disqus: hackmd.
first="$(head -n 1 "$file")"
if [[ "$first" != "---" ]]; then
  err "missing YAML frontmatter at line 1 (expected '---' with title and disqus: hackmd)"
else
  fm_end="$(awk 'NR > 1 && /^---[[:space:]]*$/ { print NR; exit }' "$file")"
  if [[ -z "$fm_end" ]]; then
    err "unclosed YAML frontmatter"
    fm_end=1
  else
    fm_block="$(sed -n "2,$((fm_end - 1))p" "$file")"
    if echo "$fm_block" | grep -q -E "^title:[[:space:]]*['\"]?Note: "; then
      ok "frontmatter has title: 'Note: ...'"
    else
      err "frontmatter missing \"title: 'Note: <標題>'\""
    fi
    if echo "$fm_block" | grep -q -E "^disqus:[[:space:]]*hackmd[[:space:]]*$"; then
      ok "frontmatter has disqus: hackmd"
    else
      err "frontmatter missing 'disqus: hackmd'"
    fi
  fi
fi

# 2. Setext title (Note: ... + ===) and [TOC].
setext_eq_line="$(grep -n -E '^===+[[:space:]]*$' "$prose" | head -n 1 | cut -d: -f1 || true)"
if grep -q -E '^Note: .+' "$prose" && [[ -n "$setext_eq_line" ]]; then
  ok "setext 'Note: <標題>' + '===' present"
else
  err "missing setext title ('Note: <標題>' followed by '===')"
fi

toc_line="$(grep -n -E '^\[TOC\][[:space:]]*$' "$prose" | head -n 1 | cut -d: -f1 || true)"
if [[ -n "$toc_line" ]]; then
  ok "[TOC] present (line ${toc_line})"
else
  err "missing [TOC] below intro"
fi

# 3. Author intro block between Setext '===' and [TOC] + _intro.txt lifecycle state check.
first_h2_line="$(grep -n -E '^## ' "$prose" | head -n 1 | cut -d: -f1 || true)"
intro_file="${dir}/_intro.txt"
intro_file_has_text=0
intro_file_wrapped_comment=0

if [[ -f "$intro_file" ]]; then
  if grep -q -E '[^[:space:]]' "$intro_file"; then
    intro_file_has_text=1
    first_nonempty="$(grep -E '[^[:space:]]' "$intro_file" | head -n 1)"
    last_nonempty="$(grep -E '[^[:space:]]' "$intro_file" | tail -n 1)"
    if echo "$first_nonempty" | grep -q -E -- '^[[:space:]]*<!--' && echo "$last_nonempty" | grep -q -E -- '-->[[:space:]]*$'; then
      intro_file_wrapped_comment=1
      err "_intro.txt is wrapped in <!-- ... --> HTML comment; strip comment tags so the intro will not be invisible on HackMD"
    else
      ok "_intro.txt has content and is not wrapped in HTML comment"
    fi
  else
    warn "_intro.txt is empty (0-byte placeholder created; waiting for author to write intro)"
  fi
else
  warn "_intro.txt does not exist yet (create an empty _intro.txt for the author to write the intro)"
fi

if [[ -n "$toc_line" && -n "$first_h2_line" && "$toc_line" -gt "$first_h2_line" ]]; then
  err "[TOC] appears after first ## (line ${toc_line} > ${first_h2_line}); place [TOC] after intro and before first ##"
fi

after_toc_visible=""
if [[ -n "$toc_line" && -n "$first_h2_line" && "$first_h2_line" -gt "$toc_line" ]]; then
  after_toc_visible="$(sed -n "$((toc_line + 1)),$((first_h2_line - 1))p" "$prose" \
    | sed -E 's/<!--.*-->//g' | grep -E '[^[:space:]]' || true)"
fi

if [[ -n "$setext_eq_line" && -n "$toc_line" ]]; then
  if (( toc_line <= setext_eq_line )); then
    err "[TOC] appears above Setext title '===' (line ${toc_line} <= ${setext_eq_line})"
  else
    intro_visible="$(sed -n "$((setext_eq_line + 1)),$((toc_line - 1))p" "$prose" \
      | sed -E 's/<!--.*-->//g' | grep -E '[^[:space:]]' || true)"
    if [[ -n "$intro_visible" ]]; then
      if [[ ! -f "$intro_file" ]] || (( intro_file_has_text == 0 )); then
        err "article has intro text before [TOC], but _intro.txt is missing or empty (do not ghostwrite the author's intro; load it from _intro.txt)"
      else
        ok "author intro block embedded before [TOC] (between '===' and [TOC])"
      fi
      if [[ -n "$after_toc_visible" ]]; then
        warn "unexpected text between [TOC] and first ##; keep intro before [TOC]"
      fi
    else
      if [[ -n "$after_toc_visible" ]]; then
        err "intro text found between [TOC] and first ##; move _intro.txt before [TOC] (between '===' and [TOC])"
      elif (( intro_file_has_text == 1 && intro_file_wrapped_comment == 0 )); then
        err "_intro.txt already has content, but article intro block before [TOC] is still empty/commented (embed _intro.txt before [TOC])"
      else
        warn "article intro block between Setext '===' and [TOC] is a placeholder comment until _intro.txt is filled"
      fi
    fi
  fi
fi

# 4. First H2 should be conclusion / TL;DR; headings should not be numbered.
if [[ -n "$first_h2_line" ]]; then
  first_h2_text="$(sed -n "${first_h2_line}p" "$prose")"
  if echo "$first_h2_text" | grep -q -iE '結論|TL;DR'; then
    ok "first ## section is conclusion / TL;DR (${first_h2_text})"
  else
    warn "first ## section should be conclusion / TL;DR (found: ${first_h2_text})"
  fi
fi

numbered_h="$(grep -n -E '^#{1,5} +[0-9]+[.、]([^0-9.]|$)' "$prose" || true)"
if [[ -n "$numbered_h" ]]; then
  err "numbered headings found; leave heading numbering to [TOC]"
  echo "$numbered_h" | show
else
  ok "headings not numbered"
fi

# 5. Single condensed Workflow mermaid diagram + safe syntax check.
if grep -q -E '^## Workflow' "$prose"; then
  ok "section present: ## Workflow"
else
  err "missing section: ## Workflow"
fi

mermaid_count="$(grep -c -E '^```mermaid[[:space:]]*$' "$file" || true)"
if (( mermaid_count == 0 )); then
  err "no mermaid diagram found; add 1 condensed graph TD under ## Workflow"
elif (( mermaid_count > 1 )); then
  warn "${mermaid_count} mermaid diagrams found; keep only 1 overview diagram and link details to playbook.md"
else
  ok "single condensed mermaid diagram (1 block)"
fi

awk '/^```mermaid/ { in_m = 1; next } in_m && /^```/ { in_m = 0; next } in_m { print NR ":" $0 }' "$file" > "$mermaid_tmp"
if [[ -s "$mermaid_tmp" ]]; then
  odd_quotes="$(awk -F'"' '(NF - 1) % 2 != 0 { print }' "$mermaid_tmp" || true)"
  if [[ -n "$odd_quotes" ]]; then
    err "unpaired double quotes in mermaid block:"
    echo "$odd_quotes" | show
  else
    ok "mermaid quotes paired"
  fi
  bad_end_id="$(grep -E '(:[[:space:]]*end[[:space:]]*[\[({>:-]|-->[[:space:]]*(\|[^|]*\|[[:space:]]*)?end([[:space:]]|$|[\[({]))' "$mermaid_tmp" || true)"
  if [[ -n "$bad_end_id" ]]; then
    err "reserved word 'end' used as mermaid node ID:"
    echo "$bad_end_id" | show
  else
    ok "mermaid avoids reserved 'end' node ID"
  fi
fi

# 6. Images in "## 畫面" follow release-readme rules (max 3, alt text, docs/images/* < 300 KB).
images_check() {
  local in_screens=0 n=0 lineno=0 line alt path size
  local heading_re='^##[[:space:]].*畫面' image_re='^!\[([^]]*)\]\(([^)]+)\)[[:space:]]*$'
  while IFS= read -r line; do
    lineno=$((lineno + 1))
    if [[ "$line" == "## "* ]]; then
      if [[ "$line" =~ $heading_re ]]; then in_screens=1; else in_screens=0; fi
    fi
    [[ "$line" == *'!['* ]] || continue
    # Allow author meme/intro images before [TOC] (or before first H2 if [TOC] is missing).
    if [[ -n "$toc_line" ]] && (( lineno < toc_line )); then
      continue
    elif [[ -z "$toc_line" && -n "$first_h2_line" ]] && (( lineno < first_h2_line )); then
      continue
    fi
    if (( in_screens == 0 )); then
      warn "line ${lineno}: image outside author intro and ## 畫面"
      continue
    fi
    n=$((n + 1))
    if [[ "$line" =~ $image_re ]]; then
      alt="${BASH_REMATCH[1]}"; path="${BASH_REMATCH[2]}"
      [[ -n "$alt" ]] || err "line ${lineno}: image in ## 畫面 missing alt text"
      case "$path" in
        docs/images/*)
          if [[ -f "${dir}/${path}" ]]; then
            size="$(wc -c < "${dir}/${path}" | tr -d ' ')"
            (( size > 300000 )) && warn "line ${lineno}: ${path} is ${size} bytes; keep illustrations under 300 KB"
          else
            err "line ${lineno}: image file missing: ${path}"
          fi
          ;;
        https://*) ;;
        *) warn "line ${lineno}: image path '${path}' should be under docs/images/ (or https:// image host when publishing)" ;;
      esac
    else
      err "line ${lineno}: image line in ## 畫面 must be standalone ![alt](path)"
    fi
  done < "$prose"
  if (( n > 3 )); then err "${n} images in ## 畫面; keep it to at most 3"; fi
  if (( n > 0 )); then ok "${n} illustration(s) checked in ## 畫面"; fi
}
images_check

# 7. Limitations, Ref. (no bullets!), and trailing tags.
if grep -q -iE '限制|Limitations' "$prose"; then
  ok "Limitations / 評測邊界 present"
else
  err "missing Limitations / 限制 section or callout"
fi

ref_line="$(grep -n -E '^## Ref\.' "$prose" | head -n 1 | cut -d: -f1 || true)"
if [[ -z "$ref_line" ]]; then
  err "missing section: ## Ref."
else
  ok "section present: ## Ref."
  ref_end="$(awk -v s="$ref_line" 'NR > s && (/^## / || /^###### tags:/) { print NR; exit }' "$prose")"
  [[ -n "$ref_end" ]] || ref_end=$(( $(wc -l < "$prose") + 1 ))
  ref_bullets="$(sed -n "$((ref_line + 1)),$((ref_end - 1))p" "$prose" | grep -E '^[[:space:]]*[-*+] ' || true)"
  if [[ -n "$ref_bullets" ]]; then
    err "## Ref. uses bullet markers (* or -); write one [Label](URL) per line without bullets:"
    echo "$ref_bullets" | show
  else
    ok "## Ref. links have no bullet markers"
  fi
fi

if grep -q -E '^###### tags:[[:space:]]*`[^`]+`' "$prose"; then
  ok "trailing '###### tags:' present"
else
  err "missing '###### tags: \`tag\`' line at end of article"
fi

# 8. Relative links must point to files that actually exist (prevents dead links to nonexistent README.md/playbook.md/LICENSE).
links_check() {
  local broken=0 lineno target
  while IFS=$'\t' read -r lineno target; do
    [[ -n "$target" ]] || continue
    if [[ ! -e "${dir}/${target}" ]]; then
      err "line ${lineno}: broken relative link '${target}' (file does not exist; do not link to nonexistent README.md / playbook.md / LICENSE)"
      broken=$((broken + 1))
    fi
  done < <(
    awk '
      {
        line = $0
        gsub(/<!--[^>]*-->/, "", line)
        gsub(/`[^`]*`/, "", line)
        gsub(/!\[[^]]*\]\([^)]*\)/, "", line)
        while (match(line, /\[[^]]+\]\([^)]+\)/)) {
          tok = substr(line, RSTART, RLENGTH)
          line = substr(line, RSTART + RLENGTH)
          p = index(tok, "](")
          if (p > 0) {
            t = substr(tok, p + 2, length(tok) - p - 2)
            sub(/[[:space:]].*$/, "", t)
            sub(/#.*$/, "", t)
            if (t != "" && t !~ /^(https?:|mailto:|ftp:)/ && t !~ /<.*>/) {
              printf("%d\t%s\n", NR, t)
            }
          }
        }
      }
    ' "$prose"
  )
  if (( broken == 0 )); then
    ok "all relative file links exist on disk"
  fi
}
links_check

# 9. Length, personal paths, and placeholders.
lines="$(wc -l < "$file" | tr -d ' ')"
if (( lines > 250 )); then
  err "${lines} lines; hard limit is 250 — move script-level detail to playbook.md"
elif (( lines > 180 )); then
  warn "${lines} lines; aim for 120–180 lines"
else
  ok "${lines} lines"
fi

paths="$(grep -n -E '/Users/[A-Za-z0-9_.-]+/' "$file" || true)"
if [[ -n "$paths" ]]; then
  err "personal absolute path found:"
  echo "$paths" | show
else
  ok "no personal absolute paths"
fi

placeholders="$(sed -E 's/<!--.*-->//g' "$prose" | grep -n -E '<[^<>`]+>' | grep -v -E '</?del>' || true)"
if [[ -n "$placeholders" ]]; then
  warn "placeholders left outside code blocks:"
  echo "$placeholders" | show
else
  ok "no placeholders outside code blocks"
fi

echo
if (( errors > 0 )); then echo "FAILED: ${errors} error(s)"; exit 1; fi
echo "PASSED"
