#!/bin/bash
# Test de bout en bout : ./smoke.sh http://hote:port
B=${1:-http://localhost:8080}; fail=0
curl -fsS $B/besoins/health.php; echo
for u in admin@admin.com chef@company.com frank.idrissi@solutions.net; do
  j=$(mktemp)
  t=$(curl -s -c $j $B/besoins/login.php | grep -o 'name="csrf_token" value="[a-f0-9]*' | grep -o '[a-f0-9]*$')
  loc=$(curl -s -b $j -c $j -o /dev/null -w '%{redirect_url}' -d "csrf_token=$t&login=1&email=$u&password=Demo@2026" $B/besoins/login.php)
  code=$(curl -s -b $j -o /tmp/p.html -w '%{http_code}' $loc)
  err=$(grep -cE 'Fatal error|Warning</b>' /tmp/p.html)
  adm=$(curl -s -b $j -o /dev/null -w '%{http_code}' $B/besoins/pages/liste-utilisateurs.php)
  echo "$u -> ${loc#$B} HTTP $code erreurs=$err page_admin=$adm"
  [ $code = 200 ] || fail=1
done
exit $fail
