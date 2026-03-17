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

kubectl apply -f .\Mirroring\httpbin.yaml 
kubectl apply -f .\Mirroring\curl.yaml
kubectl apply -f .\Mirroring\virtualservice.yaml

# kubectl logs "$(kubectl get pod -l app=httpbin,version=v1 -o jsonpath='{.items..metadata.name}')" -c httpbin -f
# kubectl logs "$(kubectl get pod -l app=httpbin,version=v2 -o jsonpath='{.items..metadata.name}')" -c httpbin -f

DisplayStep "Show all routing to v1"
# kubectl exec deploy/curl -c curl -- curl -sS http://httpbin:8000/headers

kubectl apply -f .\Mirroring\virtualservice-mirroring.yaml
DisplayStep "Show all mirroring to v2"
# kubectl exec deploy/curl -c curl -- curl -sS http://httpbin:8000/headers

kubectl apply -f .\Mirroring\virtualservice-mirroring-header.yaml
# kubectl exec deploy/curl -c curl -- curl -sS http://httpbin:8000/headers -H "segment: alpha"
DisplayStep "Show mirroring to v2"
# kubectl exec deploy/curl -c curl -- curl -sS http://httpbin:8000/headers
DisplayStep "Show not mirroring"


CleanUp