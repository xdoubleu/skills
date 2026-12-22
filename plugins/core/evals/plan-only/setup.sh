#!/usr/bin/env bash
. eval-lib.sh
new_repo repo
mkdir src
cat > src/export.js <<'JS'
const rows = [["a", 1], ["b", 2]];

function main() {
  for (const row of rows) console.log(row.join(","));
}

main();
JS
echo "# Export tool: \`node src/export.js\` prints rows as CSV" > README.md
commit "Initial commit"
push_main
