#!/usr/bin/env bash
. eval-lib.sh
new_repo repo
mkdir -p src
cat > package.json <<'JSON'
{ "name": "demo", "type": "module", "scripts": { "lint": "eslint src" } }
JSON
cat > eslint.config.js <<'JS'
export default [{ rules: { "no-unused-vars": "error" } }];
JS
cat > src/orders.js <<'JS'
export const total = (orders) => {
  console.log("total", orders);
  return orders.reduce((sum, o) => sum + o.price, 0);
};
JS
commit "Initial commit"
push_main
