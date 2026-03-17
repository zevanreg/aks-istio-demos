Set-Location $PSScriptRoot

. "..\common.ps1"

$CLUSTER='vikkzl-istio-demo'
$RESOURCE_GROUP='rg-istio-demo'
$LOCATION='swedencentral'
$VM_SKU="Standard_D2as_v6"
$TARGET_ARCH = "win"

az provider register --namespace Microsoft.ContainerService

az group create --name $RESOURCE_GROUP --location $LOCATION

az aks create `
    --resource-group $RESOURCE_GROUP `
    --name $CLUSTER `
    --node-vm-size 'Standard_DS2_v2' `
    --nodepool-taints CriticalAddonsOnly=true:NoExecute `
    --enable-asm `
    --revision $REVISION `
    --network-plugin azure `
    --node-count 1 `
    --generate-ssh-keys

az aks nodepool add --cluster-name $CLUSTER `
    --resource-group $RESOURCE_GROUP `
    --name userpool `
    --node-count 1 `
    --node-vm-size $VM_SKU `
    --mode User

az aks get-credentials --resource-group $RESOURCE_GROUP --name $CLUSTER --overwrite-existing
az aks show --resource-group $RESOURCE_GROUP --name $CLUSTER  --query 'serviceMeshProfile.mode'

kubectl get pods -n aks-istio-system

$ISTIO_IMAGE="$(kubectl get deploy istiod-$REVISION -n aks-istio-system -o jsonpath='{.spec.template.spec.containers[0].image}')"
$ISTIO_IMAGE -match ":.*?([0-9]+\.[0-9]+\.[0-9]+)" | Out-Null
if ($Matches[1]) {
    $ISTIO_VERSION = $Matches[1]
    Write-Output $ISTIO_VERSION
} else {
    Throw "Version not found"
}

$DownloadUrl = "https://github.com/istio/istio/releases/download/$ISTIO_VERSION/istio-$ISTIO_VERSION-$TARGET_ARCH.zip"
$OutputDir = "$PSScriptRoot\istio-$ISTIO_VERSION"
$ZipFile = "$OutputDir.zip"
Invoke-WebRequest -Uri $DownloadUrl -OutFile $ZipFile
Expand-Archive -Path $ZipFile -DestinationPath $OutputDir -Force

$IstioctlPath = "$OutputDir\istio-$ISTIO_VERSION\bin\istioctl.exe"
$DestinationPath = "C:\Tools"
if (!(Test-Path -Path $DestinationPath)) {
    New-Item -ItemType Directory -Path $DestinationPath
}
Copy-Item -Path $IstioctlPath -Destination $DestinationPath -Force
Remove-Item -Path $ZipFile -Force

az aks mesh enable-ingress-gateway --resource-group $RESOURCE_GROUP --name $CLUSTER --ingress-gateway-type external
kubectl get svc aks-istio-ingressgateway-external -n aks-istio-ingress

# Prometheus - metrics
Invoke-WebRequest -Uri "https://raw.githubusercontent.com/istio/istio/release-${ISTIO_RELEASE}/samples/addons/prometheus.yaml" -UseBasicParsing | 
    ForEach-Object { $_ -replace 'istio-system', 'aks-istio-system' } | 
    Out-File -FilePath prometheus.yaml -Encoding utf8
kubectl apply -f prometheus.yaml

# Grafana - monitoring and metrics dashboards
Invoke-WebRequest -Uri "https://raw.githubusercontent.com/istio/istio/release-${ISTIO_RELEASE}/samples/addons/grafana.yaml" -UseBasicParsing | 
    ForEach-Object { $_ -replace 'istio-system', 'aks-istio-system' } | 
    Out-File -FilePath grafana.yaml -Encoding utf8
kubectl apply -f grafana.yaml

# <#
# kubectl port-forward -n aks-istio-system svc/grafana 3000:3000
# # Browse to Grafana: http://localhost:3000
# #>

# Jaeger - distributed tracing
# Invoke-WebRequest -Uri "https://raw.githubusercontent.com/istio/istio/release-${ISTIO_RELEASE}/samples/addons/jaeger.yaml" -UseBasicParsing | 
#     ForEach-Object { $_ -replace 'istio-system', 'aks-istio-system' } | 
#     Out-File -FilePath jaeger.yaml -Encoding utf8
# kubectl apply -f jaeger.yaml

<#
# View distributed traces in Jaeger
JAEGER_POD=$(kubectl get pods -n aks-istio-system --no-headers  --selector app=jaeger | awk 'NR==1{print $1}')
kubectl port-forward -n aks-istio-system $JAEGER_POD 16686:16686

# Generate some traffic
for i in $(seq 1 100); do curl -o /dev/null -s -w "Request: ${i}, Response: %{http_code}\n" "$PRODUCT_PAGE"; done
#>


# Kiali installation
helm repo add kiali https://kiali.org/helm-charts
helm repo update

helm install `
    --set cr.create=true `
    --set cr.namespace=aks-istio-system `
    --namespace aks-istio-system `
    --create-namespace `
    kiali-operator `
    kiali/kiali-operator

# Create the shared ConfigMap that Kiali expects (AKS Istio addon doesn't create it by default)
# See: https://learn.microsoft.com/en-us/azure/aks/istio-meshconfig
@"
apiVersion: v1
kind: ConfigMap
metadata:
  name: istio-shared-configmap-$REVISION
  namespace: aks-istio-system
data:
  mesh: |-
    accessLogFile: /dev/stdout
    defaultConfig:
      holdApplicationUntilProxyStarts: true
"@ | kubectl apply -f -

kubectl patch kiali kiali -n aks-istio-system --type merge --patch @"
{
  \"spec\": {
    \"auth\": {
      \"strategy\": \"anonymous\"
    },
    \"external_services\": {
      \"grafana\": {
        \"enabled\": true,
        \"in_cluster_url\": \"http://grafana.aks-istio-system:3000\",
        \"url\": \"http://grafana.aks-istio-system:3000\"
      },
      \"prometheus\": {
        \"url\": \"http://prometheus.aks-istio-system:9090\"
      },
      \"istio\": {
        \"root_namespace\": \"aks-istio-system\",
        \"config_map_name\": \"istio-$REVISION\",
        \"istiod_deployment_name\": \"istiod-$REVISION\",
        \"istio_sidecar_injector_config_map_name\": \"istio-sidecar-injector-$REVISION\"
      }
    }
  }
}
"@

# # Port forward to Istio service to access on http://localhost:20001
# kubectl port-forward svc/kiali 20001:20001 -n aks-istio-system
