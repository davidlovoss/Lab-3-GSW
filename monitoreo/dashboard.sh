#!/usr/bin/env bash
set -eu -o pipefail
cd "$(dirname "$0")/.."
while true; do
  lines=$(docker compose logs --no-log-prefix --tail 1200 nginx | awk '$1=="METRIC"{print}')
  latency=$(echo "$lines" | tail -10 | awk 'NF>=4{s+=$2;n++} END{if(n) printf "%.2f ms (%d GET)",1000*s/n,n;else print "Sin muestras"}')
  cache=$(echo "$lines" | awk '$3=="HIT"{h++} $3=="MISS"{m++} END{if(h+m)printf "%.1f%% · %d HIT / %d MISS",100*h/(h+m),h,m;else print "Sin muestras de caché"}')
  status=$(curl -fsS http://127.0.0.1:18180/nginx_status)
  ids=$(docker compose ps -q)
  resources=$(docker stats --no-stream --format '{{.Name}} | {{.CPUPerc}} | {{.MemUsage}}' $ids)
  cat > monitoreo/reporte.tmp <<HTML
<!doctype html><html lang="es"><meta charset="utf-8"><meta http-equiv="refresh" content="5"><title>SpeedRunners · Monitoreo</title>
<style>body{background:#101c2f;color:#eef6ff;font:18px system-ui;max-width:900px;margin:5vh auto;padding:20px}section{background:#20324b;padding:12px 22px;border-radius:10px;margin:12px 0}h2{color:#78e2cf;font-size:20px}pre{white-space:pre-wrap}</style>
<h1>SpeedRunners · Monitoreo</h1><p>Actualizado el $(date '+%F %T')</p>
<section><h2>Latencia media · últimos 10 GET</h2>$latency</section>
<section><h2>Aciertos de caché · ventana de hasta 1200 registros</h2>$cache</section>
<section><h2>Conexiones Nginx</h2><pre>$status</pre></section>
<section><h2>Contenedor | CPU | Memoria usada / límite</h2><pre>$resources</pre></section></html>
HTML
  mv monitoreo/reporte.tmp monitoreo/reporte.html
  echo "$(date '+%T') | $latency | $cache"
  sleep 3
done
