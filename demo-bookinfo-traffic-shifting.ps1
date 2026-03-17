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

kubectl apply -f samples/bookinfo/networking/virtual-service-reviews-50-v3.yaml
PingProducts 50
DisplayStep "Show v1 and v3 traffic split by 50/50"


kubectl apply -f samples/bookinfo/networking/virtual-service-reviews-v3.yaml
PingProducts 100
DisplayStep "Show v3 traffic is 100"

CleanUp