#!/bin/sh
# Builds the stress test of handout.cls and checks its margin column,
# once per citation option. Run from anywhere: sh tests/run.sh
# Needs lualatex, biber, pdftotext and mutool (MuPDF). BIBER=/path/to/biber
# overrides the biber that is used.
set -e
cd "$(dirname "$0")/.."
BIBER=${BIBER:-biber}
OUT=tests/build
mkdir -p $OUT

# build <jobname> <class options>
build() {
  pre="\\PassOptionsToClass{$2}{handout}\\input{tests/handout-stress.tex}"
  latex() {
    lualatex -interaction=nonstopmode -halt-on-error \
      -output-directory=$OUT -jobname="$1" "$pre" > /dev/null ||
      { echo "LaTeX error, see $OUT/$1.log"; exit 1; }
  }
  latex "$1"
  "$BIBER" --quiet "$OUT/$1" > /dev/null ||
    { echo "biber error, see $OUT/$1.blg"; exit 1; }
  latex "$1"
  latex "$1"
}

# text of the text column only, to compare the variants
textcolumn() {
  n=$(pdfinfo "$1" | awk '/^Pages/ {print $2}')
  for p in $(seq 1 "$n"); do
    pdftotext -f "$p" -l "$p" -x 0 -y 0 -W 380 -H 842 "$1" -
  done
}

status=0
for v in first all none full; do
  case $v in
    full) opt="margincitestyle=full" ;;
    *)    opt="margincites=$v" ;;
  esac
  job=handout-stress-$v
  [ $v = first ] && job=handout-stress
  build "$job" "$opt"
  echo "--- $opt"
  # T13 adds pages for its overlong notes on purpose.
  python3 -I tests/check-margins.py "$OUT/$job.pdf" --allow 'Added a page' ||
    status=1
  textcolumn "$OUT/$job.pdf" > "$OUT/$job.txt"
done

# The examples, built in their own folder as a user would.
for ex in lab-report handout; do
  (cd examples && latexmk -interaction=nonstopmode -halt-on-error \
     "$ex.tex" > /dev/null 2>&1) ||
    { echo "LaTeX error in examples/$ex.tex"; status=1; }
done
echo "--- examples/handout.tex"
python3 -I tests/check-margins.py examples/handout.pdf || status=1

# Cross-references to figures and tables (T19) must not name a section.
refs=$(pdftotext $OUT/handout-stress.pdf - | tr '\n' ' ' |
  sed -n 's/.*REFCHECK \([^.]*\)\..*/\1/p')
case "$refs" in
  "")           echo "REFS     line REFCHECK not found"; status=1 ;;
  *Abschnitt*)  echo "REFS     reference to a section: $refs"; status=1 ;;
  *)            echo "--- references: $refs" ;;
esac

# The margin options must not change anything in the text column.
for v in all none full; do
  if ! cmp -s $OUT/handout-stress.txt $OUT/handout-stress-$v.txt; then
    echo "TEXT     the text column differs between margincites=first and $v"
    status=1
  fi
done
[ $status = 0 ] && echo "all checks passed"
exit $status
