#!/usr/bin/env bash
set -eu -o pipefail
cd "$(dirname "$0")/.."
case ${1:-} in
  base) config=compose.base.yml ;;
  optimizada) config=docker-compose.yml ;;
  *) echo "Uso: bash pruebas/stress-test.sh base|optimizada"; exit 1 ;;
esac
mkdir -p evidencias
url=http://127.0.0.1:18180/
headers=$(curl -fsS -D - -o /dev/null "$url")
if [[ $headers == *X-Cache-Status* && $1 == base || $headers != *X-Cache-Status* && $1 == optimizada ]]; then
  echo "La fase indicada no coincide con Nginx."; exit 1
fi
out=evidencias/$1.txt
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
for i in {1..10}; do curl -fsS -o /dev/null -w '%{time_total}\n' "$url"; done > "$tmp"
lat=$(awk '{s+=$1} END{printf "%.2f",1000*s/NR}' "$tmp")
echo "Media curl (10 GET): $lat ms"
tag="ab-$(date +%s)-$$"
docker compose -f "$config" run --rm -T --no-deps benchmark ab -n 1000 -c 100 "http://nginx/?prueba=$tag" | tee "$tmp"
awk -F: '/^Complete requests/{n=$2+0} /^Failed requests/{f=$2+0} /^Non-2xx responses/{h=$2+0} /^Requests per second/{r=$2+0} /^Time per request/ && !t {t=$2+0} END{
if(n!=1000 || !r || !t) exit 1;
printf "Solicitudes=%d\nFallidas_AB=%d\nHTTP_no_2xx=%d\nMedia_AB_ms=%.3f\nRPS=%.2f\n",n,f,h,t,r;
}' "$tmp" > "$out.resumen"
cp "$tmp" "$out"
echo "Curl_ms=$lat" >> "$out.resumen"
read -r served good < <(docker compose -f "$config" logs --no-log-prefix nginx | awk -v tag="$tag" '$1=="METRIC" && $5==tag {n++; if($4>=200 && $4<300) ok++} END{print n+0,ok+0}')
if (( served > 1000 )); then echo "Identificador de prueba duplicado"; exit 1; fi
error=$(awk -v g="$good" 'BEGIN{printf "%.2f", (1000-g)/10}')
echo "Error_pct=$error" >> "$out.resumen"
cat "$out.resumen"
if [[ -f evidencias/base.txt.resumen && -f evidencias/optimizada.txt.resumen ]]; then
  value() { awk -F= -v k="$2" '$1==k {print $2}' "evidencias/$1.txt.resumen"; }
  for key in Curl_ms Media_AB_ms RPS Fallidas_AB HTTP_no_2xx Error_pct; do
    a=$(value base "$key"); b=$(value optimizada "$key")
    awk -F ' *[|] *' -v k="$key" -v a="$a" -v b="$b" '$2==k {print "| "k" | "a" | "b" |";next} {print}' INFORME.md > INFORME.tmp
    mv INFORME.tmp INFORME.md
  done
  awk -v a="$(value base Media_AB_ms)" -v b="$(value optimizada Media_AB_ms)" -v e="$(value optimizada Error_pct)" -v r="$(value base RPS)" -v s="$(value optimizada RPS)" -v x="$(value base Error_pct)" 'BEGIN{
    lat=100*(a-b)/a; cap=100*(s-r)/r;
    printf "La latencia media bajo carga cambió de %.2f a %.2f ms (reducción %.1f%%). La capacidad pasó de %.2f a %.2f req/s (variación %+.1f%%). Los errores pasaron de %.2f%% a %.2f%%. ",a,b,lat,r,s,cap,x,e;
    printf "Con 100 solicitudes concurrentes, %s la meta conjunta de latencia media inferior a 500 ms y errores inferiores al 1%%.\n", (b<500 && e<1)?"se alcanzó":"quedó pendiente"
  }' > "$tmp"
  awk -v result="$(cat "$tmp")" '/^Resultado medido —/{print "Resultado medido — " result;next} {print}' INFORME.md > INFORME.tmp
  mv INFORME.tmp INFORME.md
  echo "Tabla y conclusión actualizadas en INFORME.md"
fi
