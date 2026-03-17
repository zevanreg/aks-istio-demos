Set-Location $PSScriptRoot

. "..\common.ps1"

kubectl create ns bookinfo
SetNamespace "bookinfo"

kubectl label namespace bookinfo istio.io/rev=$REVISION --overwrite
kubectl apply -f https://raw.githubusercontent.com/istio/istio/release-$ISTIO_RELEASE/samples/bookinfo/platform/kube/bookinfo.yaml
kubectl apply -f https://raw.githubusercontent.com/istio/istio/release-$ISTIO_RELEASE/samples/bookinfo/networking/destination-rule-all.yaml
kubectl apply -f bookinfo-ingress.yaml
kubectl get services -n bookinfo
kubectl get pods -n bookinfo

kubectl wait --for=condition=ready pod -l app=ratings -n bookinfo --timeout=300s


$Command = "curl -sS productpage:9080/productpage | grep -o '<title>.*</title>'"
kubectl exec "$(kubectl get pod -l app=ratings -n bookinfo -o jsonpath='{.items[0].metadata.name}')" -c ratings -- bash -c $Command

$INGRESS_HOST_EXTERNAL=$(kubectl -n aks-istio-ingress get service aks-istio-ingressgateway-external -o jsonpath='{.status.loadBalancer.ingress[0].ip}')
$INGRESS_PORT_EXTERNAL=$(kubectl -n aks-istio-ingress get service aks-istio-ingressgateway-external -o jsonpath="{.spec.ports[?(@.name=='http2')].port}")
$GATEWAY_URL_EXTERNAL = "${INGRESS_HOST_EXTERNAL}:${INGRESS_PORT_EXTERNAL}"
$PRODUCT_PAGE="http://$GATEWAY_URL_EXTERNAL/productpage"

# Fetch the content of the product page
$Content = Invoke-WebRequest -Uri $PRODUCT_PAGE -UseBasicParsing

# Extract the title using a regex
if ($Content -and $Content.Content) {
    $Title = $Content.Content -match "<title>(.*?)</title>" | Out-Null
    if ($Matches[1]) {
        Write-Output $Matches[1]
    } else {
        Write-Output "No title found."
    }
} else {
    Write-Output "Failed to fetch the product page."
}

SetNamespace "default"

<#
kubectl delete ns bookinfo
#>