#!/bin/zsh
# Counts lines in the project's tracked Swift files. Ben was curious
# Usage: ./count_loc.sh
# AI Generated

cd "$(dirname "$0")" && cd "$(git rev-parse --show-toplevel)" || exit 1

# git ls-files skips build products and package checkouts
files=("${(@f)$(git ls-files -z '*.swift' | tr '\0' '\n')}")

total=0
code=0
for file in $files; do
    [[ -f "$file" ]] || continue
    total=$(( total + $(wc -l < "$file") ))
    # Non-blank lines that aren't pure `//` comments
    code=$(( code + $(grep -Evc '^[[:space:]]*(//.*)?$' "$file") ))
done

echo "Swift files:       ${#files}"
echo "Code lines:        $code (excludes blanks and // comments)"
echo "Total lines:       $total"
