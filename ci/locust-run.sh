#!/usr/bin/env bash

set -euo pipefail

LABEL="$1"
USERS="$2"
DURATION="$3"

k() {
    minikube kubectl -- -n voting "$@"
}

NAME="locust-$LABEL"

k create configmap locust-script \
    --from-file=locustfile.py=monitoring/locustfile.py \
    --dry-run=client -o yaml | k apply -f -

k delete job "$NAME" --ignore-not-found=true

cat <<EOF | k apply -f -
apiVersion: batch/v1
kind: Job
metadata:
  name: $NAME
spec:
  backoffLimit: 0
  template:
    spec:
      restartPolicy: Never
      containers:
        - name: locust
          image: locustio/locust:2.31.8
          args:
            - "-f"
            - "/mnt/locust/locustfile.py"
            - "--headless"
            - "--host"
            - "http://vote"
            - "--users"
            - "$USERS"
            - "--spawn-rate"
            - "5"
            - "--run-time"
            - "$DURATION"
          volumeMounts:
            - name: locust-script
              mountPath: /mnt/locust
      volumes:
        - name: locust-script
          configMap:
            name: locust-script
EOF

k logs -f job/"$NAME" \
    --pod-running-timeout=180s

k get job "$NAME"
