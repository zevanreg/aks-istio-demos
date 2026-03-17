function CleanUp ([string] $done) {
    kubectl delete ns demo
    SetNamespace "default"
    Exit
}

Set-Location $PSScriptRoot

. ".\common.ps1"

kubectl create ns demo
kubectl label namespace demo istio.io/rev=$REVISION --overwrite
SetNamespace "demo"

kubectl apply -f samples/httpbin/httpbin.yaml
kubectl apply -f samples/httpbin/sample-client/fortio-deploy.yaml

DisplayStep 'Open a new terminal tab and open logs for httpbin service
kubectl logs "$(kubectl get pod -l app=httpbin,version=v1 -o jsonpath=''{.items..metadata.name}'')" -c httpbin -f
'
$FORTIO_POD=$(kubectl get pods -l app=fortio -o jsonpath='{.items[0].metadata.name}')
DisplayStep "Open a new terminal tab and run:
`$FORTIO_POD='$($FORTIO_POD)'
"

DisplayStep 'Request must be successful
kubectl exec "$FORTIO_POD" -c fortio -- /usr/bin/fortio curl -quiet http://httpbin:8000/get
'

DisplayStep 'Call the service with two concurrent connections (-c 2) and send 20 requests (-n 20), all should pass
kubectl exec "$FORTIO_POD" -c fortio -- /usr/bin/fortio load -c 2 -qps 0 -n 20 -loglevel Warning http://httpbin:8000/get
'

DisplayStep "Apply circuit breaker"
kubectl apply -f .\CircuitBreaker\destination-rule-cb-policy.yaml

DisplayStep 'Call the service with two concurrent connections (-c 2) and send 20 requests (-n 20), few should fail
kubectl exec "$FORTIO_POD" -c fortio -- /usr/bin/fortio load -c 2 -qps 0 -n 20 -loglevel Warning http://httpbin:8000/get
'

DisplayStep 'Call the service with three concurrent connections (-c 3) and send 20 requests (-n 20), should be more failures
kubectl exec "$FORTIO_POD" -c fortio -- /usr/bin/fortio load -c 3 -qps 0 -n 30 -loglevel Warning http://httpbin:8000/get
'

DisplayStep 'Run for 5 minute with slow request rate
kubectl exec "$FORTIO_POD" -c fortio -- /usr/bin/fortio load -c 1 -t 5m -qps 0.4 -loglevel Warning http://httpbin:8000/get
'

$part1 = "Open a new terminal tab and generate 501 errors
`$FORTIO_POD='$($FORTIO_POD)'
1..3 | % { kubectl exec '$FORTIO_POD' -c fortio -- /usr/bin/fortio curl -quiet http://httpbin:8000/status/501 }; "
$part2 =  '10..0 | % { Write-Host "`rTime remaining: $_ " -NoNewline -ForegroundColor Yellow; Start-Sleep -Seconds 1 }; Write-Host ""'

DisplayStep "Observe 10s without requests:
$part1$part2
"

# DisplayStep 'Query the istio-proxy stats to see more
# kubectl exec "$FORTIO_POD" -c istio-proxy -- bash -c "pilot-agent request GET stats | grep httpbin | grep pending"
# '

# DisplayStep "Wait"

CleanUp