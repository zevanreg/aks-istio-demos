function CleanUp ([string] $done) {
    kubectl delete ns foo
    kubectl delete ns bar
    kubectl delete ns legacy
    kubectl delete -f .\AuthN\peer-authentication-mesh.yaml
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
SendRequests

DisplayStep "Show no PeerAuthentication exists"
kubectl get peerauthentication --all-namespaces

DisplayStep "Show mTLS in Kiali"
kubectl get destinationrules.networking.istio.io --all-namespaces -o yaml | Select-String "host:"

SendRequests

DisplayStep "Show mTLS from header"
((kubectl exec "$(kubectl get pod -l app=curl -n foo -o jsonpath='{.items..metadata.name}')" -c curl -n foo -- sh -c "curl -s http://httpbin.foo:8000/headers -s") | ConvertFrom-Json).headers.'X-Forwarded-Client-Cert'[0]

DisplayStep "Show no mTLS in header"
(kubectl exec "$(kubectl get pod -l app=curl -n foo -o jsonpath='{.items..metadata.name}')" -c curl -n foo -- curl http://httpbin.legacy:8000/headers -s) | Select-String "X-Forwarded-Client-Cert"


DisplayStep "Enforcing STRICT mTLS on the mesh level"
kubectl apply -f .\AuthN\peer-authentication-mesh.yaml
SendRequests
DisplayStep "Show requests failing with mTLS enabled from legacy namespace to foo and bar"
kubectl delete -f .\AuthN\peer-authentication-mesh.yaml


DisplayStep "Enforcing STRICT mTLS on the namespace level"
kubectl apply -f .\AuthN\peer-authentication-namespace.yaml
SendRequests
DisplayStep "Show requests failing with mTLS enabled from legacy to foo"

DisplayStep "Enforcing STRICT mTLS on the workload level"
kubectl apply -f .\AuthN\peer-authentication-workload.yaml
SendRequests
DisplayStep "Show requests failing with mTLS enabled from legacy to foo and bar"

DisplayStep "Disabling STRICT mTLS on the workload level"
kubectl apply -f .\AuthN\peer-authentication-namespace-precedence.yaml
SendRequests
DisplayStep "Show requests succeed with mTLS disabled from legacy to foo"

CleanUp