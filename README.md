# Istio Demos (AKS + ASM)

Hands-on PowerShell demos for Azure Kubernetes Service (AKS) with the Istio add-on (Azure Service Mesh), focused on traffic management and security scenarios.

## What is in this folder

- Setup automation for AKS + ASM and Bookinfo deployment
- Guided demo scripts for:
  - Traffic routing
  - Traffic shifting
  - Timeouts
  - Retries
  - Circuit breaking
  - Traffic mirroring
  - Peer authentication
  - Request authentication / authorization
- Scenario-specific YAML manifests in:
  - `AuthN/`
  - `CircuitBreaker/`
  - `Mirroring/`
  - `Retry/`
  - `Timeout/`
- Upstream Istio sample assets under `samples/`

## Prerequisites

- Windows PowerShell 7+ (recommended)
- Azure CLI (`az`) authenticated to a subscription with AKS permissions
- `kubectl`
- `helm`
- Internet access to fetch Istio sample manifests and JWT samples

## Quick start

1. Open a terminal in this folder.
2. Provision AKS + ASM and observability add-ons:

```powershell
cd .\Setup
.\setup.ps1
```

3. Deploy Bookinfo:

```powershell
.\install_bookinfo.ps1
```

4. Return to the root folder and run a demo script:

```powershell
cd ..
.\demo-bookinfo-traffic-routing.ps1
```

## Demo scripts

Bookinfo traffic management:

- `demo-bookinfo-traffic-routing.ps1`
- `demo-bookinfo-traffic-shifting.ps1`
- `demo-bookinfo-traffic-timeout.ps1`
- `demo-bookinfo-traffic-retry.ps1`
- `demo-bookinfo-traffic-circuit-breaker.ps1`
- `demo-bookinfo-traffic-mirroring.ps1`

HTTPBin auth and mirroring:

- `demo-httpbin-peer-auth.ps1`
- `demo-httpbin-request-auth.ps1`
- `demo-httpbin-traffic-mirroring.ps1`

Most scripts are interactive and pause with prompts via `DisplayStep` in `common.ps1`.

## Useful notes

- Current revision is defined in `common.ps1` as:
  - `$REVISION = "asm-1-28"`
- Scripts use the following namespaces depending on scenario:
  - `bookinfo`, `demo`, `foo`, `bar`, `legacy`
- External ingress host/port are discovered from:
  - service `aks-istio-ingressgateway-external` in namespace `aks-istio-ingress`

## Typical workshop flow

1. `Setup/setup.ps1`
2. `Setup/install_bookinfo.ps1`
3. `demo-bookinfo-traffic-routing.ps1`
4. `demo-bookinfo-traffic-shifting.ps1`
5. `demo-bookinfo-traffic-timeout.ps1`
6. `demo-bookinfo-traffic-retry.ps1`
7. `demo-bookinfo-traffic-circuit-breaker.ps1`
8. `demo-bookinfo-traffic-mirroring.ps1`
9. `demo-httpbin-peer-auth.ps1`
10. `demo-httpbin-request-auth.ps1`
11. `demo-httpbin-traffic-mirroring.ps1`

## Cleanup

Many scripts include cleanup functions that remove temporary namespaces/manifests. If you need full environment teardown, delete AKS resources from Azure:

```powershell
az group delete --name rg-istio-demo --yes --no-wait
```

## Troubleshooting

- Verify cluster and context:

```powershell
kubectl config current-context
kubectl get nodes
```

- Verify Istio add-on pods:

```powershell
kubectl get pods -n aks-istio-system
```

- Verify Bookinfo workload:

```powershell
kubectl get pods -n bookinfo
```
