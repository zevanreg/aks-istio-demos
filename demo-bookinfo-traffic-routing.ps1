function CleanUp ([string] $done) {
    kubectl delete -f samples/bookinfo/networking/virtual-service-all-v1.yaml
    SetNamespace "default"
    Exit
}

Set-Location $PSScriptRoot

. ".\common.ps1"

SetNamespace "bookinfo"

PingProducts 5
DisplayStep "Show random routing in browser and Kiali"

kubectl apply -f samples/bookinfo/networking/virtual-service-all-v1.yaml
PingProducts 10
DisplayStep "Show all routing to v1"

kubectl apply -f samples/bookinfo/networking/virtual-service-reviews-test-v2.yaml
PingProducts 5
DisplayStep "Login as jason in app and show v2"

DisplayStep "Login as bob in app and show v1"

CleanUp