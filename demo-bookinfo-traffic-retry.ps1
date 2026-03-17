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

$FORTIO_POD=$(kubectl get pods -l app=fortio -o jsonpath='{.items[0].metadata.name}')
Write-Host "`$FORTIO_POD='$($FORTIO_POD)'"

DisplayStep 'Open logs for httpbin service
kubectl logs "$(kubectl get pod -l app=httpbin,version=v1 -o jsonpath=''{.items..metadata.name}'')" -c httpbin -f
'

DisplayStep 'Request must be fail once
kubectl exec "$FORTIO_POD" -c fortio -- /usr/bin/fortio curl -quiet http://httpbin:8000/status/501
'

DisplayStep "Deploy virtual service with retry"
kubectl apply -f .\Retry\virtual-service-reviews-v3-retry.yaml

DisplayStep 'Request failing with 5xx must be retried 3 times
kubectl exec "$FORTIO_POD" -c fortio -- /usr/bin/fortio curl -quiet http://httpbin:8000/status/501
'

DisplayStep 'Request failing not with 5xx must not be retried
kubectl exec "$FORTIO_POD" -c fortio -- /usr/bin/fortio curl -quiet http://httpbin:8000/status/404
'

CleanUp