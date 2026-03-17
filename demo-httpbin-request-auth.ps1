function CleanUp ([string] $done) {
    kubectl delete ns foo
    kubectl delete ns bar
    kubectl delete ns legacy
    kubectl delete -f .\AuthN\authorization-policy-path.yaml
    kubectl delete -f .\AuthN\request-authentication-jwt.yaml
    Exit
}

function SendRequests()
{
    $namespaces = @("foo", "bar", "legacy")
    foreach ($from in $namespaces) {
        foreach ($to in $namespaces) {
            $curlPod = kubectl get pod -l app=curl -n $from -o jsonpath="{.items..metadata.name}"
            kubectl exec $curlPod -c curl -n $from -- curl -s "http://httpbin.$($to):8000/ip" -s -o /dev/null -w "curl.$from to httpbin.$to %{http_code}`n"
        }
    }
}

Set-Location $PSScriptRoot

. ".\common.ps1"

# Create namespace 'foo'
kubectl create ns foo
kubectl label namespace foo istio.io/rev=$REVISION --overwrite

# Deploy httpbin and curl in namespace 'foo' with Istio sidecar injection
istioctl kube-inject -f samples/httpbin/httpbin.yaml -i aks-istio-system -r $REVISION | kubectl apply -n foo -f -
istioctl kube-inject -f samples/curl/curl.yaml -i aks-istio-system -r $REVISION | kubectl apply -n foo -f -

# Create namespace 'bar'
kubectl create ns bar
kubectl label namespace bar istio.io/rev=$REVISION --overwrite

# Deploy httpbin and curl in namespace 'bar' with Istio sidecar injection
istioctl kube-inject -f samples/httpbin/httpbin.yaml -i aks-istio-system -r $REVISION | kubectl apply -n bar -f -
istioctl kube-inject -f samples/curl/curl.yaml -i aks-istio-system -r $REVISION | kubectl apply -n bar -f -

# Create namespace 'legacy'
kubectl create ns legacy

# Deploy httpbin and curl in namespace 'legacy' without Istio sidecar injection
kubectl apply -f samples/httpbin/httpbin.yaml -n legacy
kubectl apply -f samples/curl/curl.yaml -n legacy


# kubectl exec "$(kubectl get pod -l app=curl -n bar -o jsonpath='{.items..metadata.name}')" -c curl -n bar -- curl http://httpbin.foo:8000/ip -s -o /dev/null -w "%{http_code}\n"

SendRequests

#REQUESTAUTH
kubectl apply -f samples/httpbin/httpbin-gateway.yaml -n foo

$INGRESS_HOST=$(kubectl -n aks-istio-ingress get service aks-istio-ingressgateway-external -o jsonpath='{.status.loadBalancer.ingress[0].ip}')
$INGRESS_PORT=$(kubectl -n aks-istio-ingress get service aks-istio-ingressgateway-external -o jsonpath="{.spec.ports[?(@.name=='http2')].port}")
$INGRESS_URL = "$($INGRESS_HOST):$($INGRESS_PORT)"
$HEADERS_URL = "$($INGRESS_URL)/headers"
$IP_URL = "$($INGRESS_URL)/ip"
curl.exe $INGRESS_URL -s -o /dev/null -w "%{http_code}\n"

Write-Host "`$HEADERS_URL='$($HEADERS_URL)'"
Write-Host "`$IP_URL='$($IP_URL)'"

DisplayStep "Create request authentication policy"
kubectl apply -f .\AuthN\request-authentication-jwt.yaml

DisplayStep '
Access allowed without token
curl.exe $HEADERS_URL -s -o /dev/null -w "%{http_code}\n"
'

DisplayStep '
Access denied with invalid token
$invalid_token = "Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIxMjM0NTY3ODkwIiwibmFtZSI6IkpvaG4gRG9lIiwiaWF0IjoxNTE2MjM5MDIyfQ.SflKxwRJSMeKKF2QT4fwpMeJf36POk6yJV_adQssw5c"
curl.exe --header "Authorization: $($invalid_token)" $HEADERS_URL -s -o /dev/null -w "%{http_code}\n"
'

DisplayStep '
Access allowed with valid token
$TOKEN=$(curl.exe -X GET https://raw.githubusercontent.com/istio/istio/release-1.25/security/tools/jwt/samples/demo.jwt -s)
curl.exe --header "Authorization: Bearer $TOKEN" $HEADERS_URL -s -o /dev/null -w "%{http_code}\n"
'

DisplayStep "Make token required for all requests with authorization policy"
kubectl apply -f .\AuthN\authorization-policy-deny-without-token.yaml

DisplayStep 'Access denied without token
curl.exe $HEADERS_URL -s -o /dev/null -w "%{http_code}\n"
'

DisplayStep "Make token required for /headers path only"
kubectl apply -f .\AuthN\authorization-policy-path.yaml

DisplayStep '
Access denied without token to /headers"
curl.exe $HEADERS_URL -s -o /dev/null -w "%{http_code}\n"
'
DisplayStep '
Access allowed without token to /ip"
curl.exe $IP_URL -s -o /dev/null -w "%{http_code}\n"
'

CleanUp