## Helm "anscharts" to simplify app deployment through Argo CD

[Helm](https://helm.sh) must be installed before using the charts. Please refer to
Helm's [documentation](https://helm.sh/docs) to get started.

Once Helm has been set up correctly, add the repo as follows:

    helm repo add anscharts https://cristiansolervicens.github.io/helmChartsII/

Refresh to get the latest updates (always do it before using the repo):

    helm repo update

Now you can look for the available charts with the command:

    helm search repo anscharts

|NAME                   |CHART VERSION  |APP VERSION     |DESCRIPTION                                 |
|-----------------------|---------------|----------------|--------------------------------------------|
|anscharts/ans-cron     |1.0.1          |1.0.0           |deployments template for ans-chile cron jobs|
|anscharts/ans-deploy   |2.4.0          |1.0.0           |deployments template for ans-chile          |

**Note:**

When you use the charts as dependencies you have to use the Chart Version, not the App Version.

To install an app with the chart (the namespace must exist, or use --create-namespace):

    helm install release-name anscharts/ans-deploy -n namespace -f values.yaml

To uninstall the chart:

    helm uninstall release-name -n namespace

To use the charts (**ans-deploy** or **ans-cron**) as a dependency:

```
apiVersion: v2
name: project
description: A Helm chart for Kubernetes

type: application
version: 0.1.0
appVersion: "1.0"

dependencies:
  - name: ans-deploy
    version: 2.4.0
    repository: https://cristiansolervicens.github.io/helmChartsII/
```

## Publicación

* El workflow `.github/workflows/release.yaml` corre con cada push a `main`: hace lint y tests, empaqueta los charts y los publica en la rama `gh-pages`, que GitHub Pages sirve en la URL de arriba.
* Una versión ya publicada no se vuelve a publicar. Para publicar un cambio hay que subir `version` en el `Chart.yaml` del chart.
* El workflow `.github/workflows/pr-checks.yaml` corre lint y tests en cada pull request hacia `main`.

## NOTAS DE MIGRACION ##

**Valores entre paréntesis son los defaults**

* Si la sección hpa no está presente no se asumirán réplicas, si está presente, pero sin especificaciones tendrá 3 replicas y escalado al 80%, se agrega ***targetCPUUtilizationPercentage*** que permite indicar en que condiciones de CPU se aplica el escalado. **Se permiten valores superiores a 100**.
* Todas las secciones de tipo **Cron** tienen un parámetro adicional, _isLocal_: true si está presente la hora se ajustará a nuestra Zona horaria local.
* Service -> timeouts -> connect (60000), read (120000), write (120000) en milisegundos y retries (3)
* No se definen requests y limites por defecto, deben indicarse explícitamente.
* Permite simultáneamente el uso de Secrets y Persistent Volume.

**2026-07-26**

* (Bug) Se corrige error al crear **deployment sin service.**
* (+) **readinessProbe** (Para que K8 sepa cuando el pod está listo para recibir peticiones)
* (+) **livenessProbe**  (Para que K8 sepa cuando el pod no está respondiendo y debe ser re-creado)
* (+) **chart ans-cron** (con **isLocal**: bool).

**ans-cron 1.0.1**

* (Bug) `isLocal` por item de `cronjobs` no funcionaba: el template leía `.Values.cron.isLocal` dentro del `range` y el render fallaba. Ahora se lee de cada item.
* Se quitan del `values.yaml` de ejemplo valores que parecían credenciales reales. Los secretos no deben ir en `env`; usar un Secret.
 

**2.3.0 (PRO-324)**

Todo es opt-in: una app que no use estas opciones renderiza exactamente igual que en 2.2.0.

* (Bug) **Una sola anotación `konghq.com/plugins`** por ingress. Antes, si se combinaban `jwt`, `apikey` e `ip_restriction`, la anotación salía duplicada y solo valía la última. Ahora se unen con coma, en este orden: `ip-restriction`, `jwt`, `apikey` + `acl`, `rate-limiting` y los extras. Con un solo plugin el valor es el mismo; con `apikey` pasa de `x-apikey, x-acl` a `x-apikey,x-acl` (sin espacio).
* (+) **`plugins: []`** por ingress, para sumar KongPlugins que ya existen en el namespace.
* (+) **`rate_limit`** por ingress. Genera el KongPlugin `<ingress>-rate-limiting` con lo que se indique. Sin el bloque no se renderiza nada.

  ```yaml
  ingress:
    - name: mi-app
      path: /mi-app
      rate_limit: { minute: 60, hour: 1000, policy: local, limit_by: ip }
  ```
* (+) **`apikey_sealed`** por ingress, en vez de `apikey` en texto plano. Genera un SealedSecret con el mismo nombre (`<ingress>-apikey-credential`) y la etiqueta `konghq.com/credential: key-auth`. Los valores se sellan con `kubeseal` antes de ponerlos en el values. Si viene `apikey` en claro, el render sigue igual que antes.

  ```yaml
  ingress:
    - name: mi-app
      path: /mi-app
      apikey_sealed: { key: <texto-sellado>, kongCredType: <texto-sellado> }
  ```
* (+) **`imagePolicy.rejectMutableTags`** (false). Con `true`, el render falla si un `deployment` o `cronTabs` tiene `tag` vacío, `latest` o `PENDIENTE*`, o si un `cron` o `cronJobs` tiene `image` sin tag o terminada en `:latest`. Escape por item: `allowMutableTag: true`.

  ```yaml
  imagePolicy: { rejectMutableTags: true }
  ```
* (+) **`imagePullPolicy`** opcional por item de `deployment`. Si no viene, no se emite.
* **`host`** sigue siendo opcional. Se recomienda definirlo, interno o público explícito, porque sin `host` el path responde en todos los hosts. No se hace obligatorio para no romper las apps 2.x existentes.
* **Tests:** `helm unittest charts/ans-deploy` y `helm unittest charts/ans-cron` (plugin helm-unittest). Corren en cada pull request (`pr-checks.yaml`) y en el workflow de publicación, antes del package.
* **Límites conocidos de 2.3.0:** una imagen fijada solo por digest (`image@sha256:...`) sin `tag` queda rechazada por `rejectMutableTags` aunque sea inmutable (hay que usar un tag fijo o `allowMutableTag: true`). `rate_limit` solo acepta valores escalares (números, textos, booleanos), no listas ni mapas.

**2.5.0 — KEDA para apps sin host (llamadas por Service o por path)**

Solo cambia el render de las apps con `keda`; el resto queda igual que en 2.4.0.

* (+) **`keda.hosts` pasa a ser opcional.** El `HTTPScaledObject` incluye siempre los nombres DNS del Service de la app (`<app>`, `<app>.<ns>`, `<app>.<ns>.svc`, `<app>.<ns>.svc.cluster.local`), además de `keda.hosts` o los host de los ingress.
* (+) El Service `<app>-keda-interceptor` lleva `konghq.com/host-header: <app>.<ns>.svc`, y los `ingress` sin `host` de una app con `keda` llevan `konghq.com/preserve-host: "false"`. Así, un path sin host que entra por Kong llega al interceptor identificado como `<app>.<ns>.svc`.
* Un CronJob (u otra app) que llamaba a `http://<app>.<ns>.svc/<path>` pasa a llamar al interceptor con ese Host. Con la app en 0, el Service no tiene pods:

  ```
  curl -H 'Host: <app>.<ns>.svc' http://keda-add-ons-http-interceptor-proxy.keda.svc:8080/<path>
  ```
* Ya no falla por falta de host.

**2.4.0 — escalado a cero con KEDA**

Todo es opt-in: una app sin `keda` renderiza igual que en 2.3.0, salvo el arreglo de `initialDelaySeconds: 0`.

* (+) **`keda`** por item de `deployment`: escala la app entre 0 y N con el [KEDA HTTP add-on](https://github.com/kedacore/http-add-on) (requiere KEDA y el add-on instalados en el cluster). Genera:
  * `HTTPScaledObject` con el nombre de la app, apuntando al Service del chart (puerto 80).
  * `PodDisruptionBudget` con `maxUnavailable: 0` (`keda.pdb: false` lo desactiva).
  * Service `ExternalName` `<app>-keda-interceptor` hacia el interceptor del add-on, con su `KongIngress` (timeouts y `retries: 0`). Uno por app, para no compartir timeouts.
  * Los `ingress` de la app pasan a apuntar a `<app>-keda-interceptor`. Los plugins (`jwt`, `apikey`, `ip_restriction`, `rate_limit`, `plugins`) siguen funcionando.
  * **No** genera HPA ni `spec.replicas`: el HPA lo crea KEDA, y Argo CD no tiene un número de réplicas que revertir.
  * El render falla si se combina con `hpa`, `replicas` o `use_grpc`, o si falta `service`, `readinessProbe` o algún host (desde 2.5.0 los hosts son opcionales).

  ```yaml
  deployment:
    - name: mi-app
      image: registry/mi-app
      tag: "1.4.2"
      service: { targetPort: 8080 }
      readinessProbe: { path: /health, port: 8080, initialDelaySeconds: 0, periodSeconds: 2 }
      terminationGracePeriodSeconds: 2100
      ingress:
        - name: mi-app
          host: mi-app.dominio.cl        # también es el host del HTTPScaledObject
          path: /
      keda:
        # hosts: [mi-app.dominio.cl]     # (hosts de los ingress)
        minReplicas: 0                   # (0)
        maxReplicas: 1                   # (1)
        targetConcurrency: 1             # (1) peticiones en curso por réplica
        scaledownPeriod: 2100            # (300) segundos sin peticiones antes de apagar: > proceso más largo
        timeouts:                        # del interceptor; sin valor se usan los del add-on
          conditionWait: 120s            # espera máxima del arranque en frío
          responseHeader: 35m            # la app responde recién al terminar
        interceptor:
          # service: keda-add-ons-http-interceptor-proxy.keda.svc.cluster.local
          # port: 8080
          timeouts: { connect: 10000, read: 2100000, write: 2100000, retries: 0 }   # (10000, 60000, 60000, 0) ms
        # pdb: false
  ```
  En Argo CD no hace falta `ignoreDifferences` en `/spec/replicas` (el chart no lo define), aunque se recomienda como red de seguridad.
* (+) **`terminationGracePeriodSeconds`** opcional por item de `deployment`. Si no viene, no se emite (30 s de Kubernetes).
* (Bug) `readinessProbe.initialDelaySeconds` y `livenessProbe.initialDelaySeconds` en `0` se convertían en 30. Ahora se respeta el 0; si no vienen, siguen siendo 30.
