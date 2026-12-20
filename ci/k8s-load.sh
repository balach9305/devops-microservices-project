#!/usr/bin/env bash

set -euo pipefail

k() {
    minikube kubectl -- -n voting "$@"
}

for level in 1 5 15 30
do
    name="voting-load-$level"

    echo "Starting workload with $level concurrent clients"

    k run "$name" \
        --image=busybox:1.36 \
        --restart=Never \
        --command -- sh -c '
            workers="$1"
            deadline=$(($(date +%s) + 90))

            for i in $(seq 1 "$workers")
            do
                (
                    while [ "$(date +%s)" -lt "$deadline" ]
                    do
                        wget -q -T 3 -O /dev/null http://vote/ || true
                        sleep 0.2
                    done
                ) &
            done

            wait
            echo "Workload phase completed"
        ' sh "$level"

    k wait \
        --for=jsonpath='{.status.phase}'=Succeeded \
        pod/"$name" --timeout=180s

    k logs "$name"

    k get hpa

    k get pods -l app=vote

    k delete pod "$name"
done
