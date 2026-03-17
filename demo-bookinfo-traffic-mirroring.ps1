function CleanUp ([string] $done) {
    kubectl delete -f samples/bookinfo/networking/virtual-service-all-v1.yaml
    SetNamespace "default"
    Exit
}

Set-Location $PSScriptRoot

. ".\common.ps1"

SetNamespace "bookinfo"

kubectl apply -f samples/bookinfo/networking/virtual-service-all-v1.yaml
PingProducts 10
DisplayStep "Show all routing to v1"

kubectl apply -f samples/bookinfo/networking/virtual-service-reviews-v1-mirroring-v3.yaml
PingProducts 100
DisplayStep "Show traffic goes to v1 and v3"


CleanUp