$REVISION="asm-1-28"

$REVISION -match "asm-.*?([0-9]+\-[0-9]+)" | Out-Null
if ($Matches[1]) {
    $ISTIO_VERSION = $Matches[1]
    Write-Output $ISTIO_VERSION
} else {
    Throw "Version not found"
}
$ISTIO_RELEASE = ($ISTIO_VERSION -split '\-')[0,1] -join "."

function SetNamespace([string]$namespace) {
    kubectl config set-context --current --namespace=$namespace
}

function GetProductUrl()
{
    $global:INGRESS_HOST_EXTERNAL=$(kubectl -n aks-istio-ingress get service aks-istio-ingressgateway-external -o jsonpath='{.status.loadBalancer.ingress[0].ip}')
    $global:INGRESS_PORT_EXTERNAL=$(kubectl -n aks-istio-ingress get service aks-istio-ingressgateway-external -o jsonpath="{.spec.ports[?(@.name=='http2')].port}")
    $global:GATEWAY_URL_EXTERNAL = "${INGRESS_HOST_EXTERNAL}:${INGRESS_PORT_EXTERNAL}"
    $global:PRODUCT_PAGE="http://$GATEWAY_URL_EXTERNAL/productpage"
}

function PingProducts([int]$count = 1)
{
    if ($null -eq $PRODUCT_PAGE) {
        GetProductUrl
    }
    1..$count | ForEach-Object { 
        curl.exe $PRODUCT_PAGE -s -o /dev/null -w "%{http_code}\n"
    }
}

function DisplayStep ([string]$message = "Press to continue") {
    $done = read-host `n$message
    if ($done -eq "X") {
        CleanUp($done) 
    }
}