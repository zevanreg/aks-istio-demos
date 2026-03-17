function CleanUp ([string] $done) {
    kubectl delete -f samples/bookinfo/networking/virtual-service-all-v1.yaml
    SetNamespace "default"
    Exit
}

Set-Location $PSScriptRoot

. ".\common.ps1"

SetNamespace "bookinfo"
kubectl apply -f samples/bookinfo/networking/virtual-service-all-v1.yaml

DisplayStep "Show in browser no delay v1"

kubectl apply -f .\Timeout\virtual-service-reviews-v2.yaml
kubectl apply -f .\Timeout\virtual-service-ratings-test-delay-2s.yaml
DisplayStep "Show in browser 2s delay v2"


kubectl apply -f .\Timeout\virtual-service-reviews-v2-timeout-0.5s.yaml
DisplayStep "Show in browser timeouts"

# DisplayStep "Login as bob in app and show v1"

CleanUp