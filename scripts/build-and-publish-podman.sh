#!/usr/bin/env bash
# Sequential Podman build & Docker Hub publish helper for thake/bbb-docker (BBB 3.0.x).
# Builds one image at a time and prunes intermediate layers to stay within host RAM/disk limits.
set -euo pipefail

cd "$(dirname "$0")/.."
NAMESPACE="${NAMESPACE:-thake}"
REGISTRY="${REGISTRY:-docker.io}"

# Allow unqualified Docker Hub image names (e.g. FROM node:22-bookworm-slim) under Podman
# even when /etc/containers/registries.conf has no unqualified-search-registries configured.
if [ -z "${CONTAINERS_REGISTRIES_CONF:-}" ]; then
    PODMAN_REG_CONF="$(mktemp /tmp/podman-registries-XXXXXX.conf)"
    trap 'rm -f "${PODMAN_REG_CONF}"' EXIT
    cat > "${PODMAN_REG_CONF}" <<'EOF'
unqualified-search-registries = ["docker.io"]
short-name-mode = "permissive"
EOF
    export CONTAINERS_REGISTRIES_CONF="${PODMAN_REG_CONF}"
fi

log() {
    echo ""
    echo "=================================================================="
    echo "[$(date '+%H:%M:%S')] $*"
    echo "=================================================================="
}

check_disk() {
    df -h / | awk 'NR==2 {print "[disk /] used="$3" avail="$4" ("$5")"}'
}

rm_local() {
    local image="$1"
    podman rmi -f "${REGISTRY}/${NAMESPACE}/${image}" "${NAMESPACE}/${image}" 2>/dev/null || true
}

build_and_push() {
    local image="$1"
    shift
    local full="${REGISTRY}/${NAMESPACE}/${image}"
    log "BUILD ${full}"
    check_disk
    podman build --format docker -t "${full}" -t "${NAMESPACE}/${image}" "$@"
    log "PUSH ${full}"
    podman push "${full}"
}

retag_and_push() {
    local src_image="$1"
    local dst_image="$2"
    local src_full="${REGISTRY}/${NAMESPACE}/${src_image}"
    local dst_full="${REGISTRY}/${NAMESPACE}/${dst_image}"
    log "RETAG ${src_image} -> ${dst_image} (identical build inputs)"
    if ! podman image exists "${src_full}"; then
        podman pull "${src_full}"
    fi
    podman tag "${src_full}" "${dst_full}"
    podman push "${dst_full}"
}

cmd="${1:-help}"
shift || true

case "$cmd" in
    base-java)
        build_and_push "bbb-docker-base-java:21" mod/base-java
        ;;

    shared)
        # Version-independent / sidecar images from bigbluebutton/docker main
        BBB_BUILD_TAG="${1:-v3.0.x-release--2026-10-21-133712}"

        build_and_push "bbb-docker-base-java:21" mod/base-java

        build_and_push "bbb-docker-periodic:v3.0.0" mod/periodic
        rm_local "bbb-docker-periodic:v3.0.0"

        build_and_push "bbb-haproxy:3.0.9" mod/haproxy
        rm_local "bbb-haproxy:3.0.9"

        build_and_push "bbb-docker-webhooks:v3.6.0" \
            --build-context src=./repos/bbb-webhooks \
            mod/webhooks
        rm_local "bbb-docker-webhooks:v3.6.0"

        build_and_push "bbb-docker-pads:v1.5.11" \
            --build-context src=./repos/bbb-pads \
            mod/bbb-pads
        rm_local "bbb-docker-pads:v1.5.11"

        build_and_push "bbb-docker-etherpad:2.4.2-s8328b77-p88f3f6b" \
            --build-arg TAG_ETHERPAD=2.4.2 \
            --build-context plugin=./repos/bbb-etherpad-plugin \
            --build-context skin=./repos/bbb-etherpad-skin \
            mod/etherpad
        rm_local "bbb-docker-etherpad:2.4.2-s8328b77-p88f3f6b"

        # bbb-webrtc-recorder v0.14.0 (used by v3.0.40) and v0.14.1 (used by v3.0.41-v3.0.44)
        for rec_tag in v0.14.0 v0.14.1; do
            git -C repos/bbb-webrtc-recorder checkout --quiet "${rec_tag}"
            build_and_push "bbb-docker-webrtc-recorder:${rec_tag}" \
                --build-context src=./repos/bbb-webrtc-recorder \
                mod/bbb-webrtc-recorder
            rm_local "bbb-docker-webrtc-recorder:${rec_tag}"
        done

        # bbb-webrtc-sfu v2.24.0
        build_and_push "bbb-docker-webrtc-sfu:v2.24.0" \
            --build-arg BBB_BUILD_TAG="${BBB_BUILD_TAG}" \
            --build-context source=./repos/bbb-webrtc-sfu \
            mod/webrtc-sfu
        rm_local "bbb-docker-webrtc-sfu:v2.24.0"

        podman builder prune -f || true
        check_disk
        ;;

    service)
        # Build & push a single per-version service:
        # ./scripts/build-and-publish-podman.sh service <svc> <TAG_BBB> <TAG_FS> <BBB_BUILD_TAG> <HASURA_TAG>
        svc="$1"
        TAG_BBB="$2"
        TAG_FS="$3"
        BBB_BUILD_TAG="$4"
        HASURA_TAG="${5:-v2.49.3}"
        TAG_PLAYBACK="v5.4.8"

        case "$svc" in
            bbb-web)
                build_and_push "bbb-docker-web:${TAG_BBB}" \
                    --build-arg BBB_BUILD_TAG="${BBB_BUILD_TAG}" \
                    --build-context src-web=./repos/bigbluebutton/bigbluebutton-web \
                    --build-context src-common-message=./repos/bigbluebutton/bbb-common-message \
                    --build-context src-common-web=./repos/bigbluebutton/bbb-common-web \
                    mod/bbb-web
                ;;
            apps-akka)
                build_and_push "bbb-docker-apps-akka:${TAG_BBB}" \
                    --build-arg BBB_BUILD_TAG="${BBB_BUILD_TAG}" \
                    --build-arg TAG_BBB="${TAG_BBB}" \
                    --build-context src-common-message=./repos/bigbluebutton/bbb-common-message \
                    --build-context src-apps-akka=./repos/bigbluebutton/akka-bbb-apps \
                    --build-context src-config=./repos/bigbluebutton/bigbluebutton-html5/private/config \
                    mod/apps-akka
                ;;
            fsesl-akka)
                build_and_push "bbb-docker-fsesl-akka:${TAG_BBB}" \
                    --build-arg BBB_BUILD_TAG="${BBB_BUILD_TAG}" \
                    --build-context src-common-message=./repos/bigbluebutton/bbb-common-message \
                    --build-context src-fsesl-client=./repos/bigbluebutton/bbb-fsesl-client \
                    --build-context src-fsesl-akka=./repos/bigbluebutton/akka-bbb-fsesl \
                    mod/fsesl-akka
                ;;
            graphql-actions)
                build_and_push "bbb-docker-graphql-actions:${TAG_BBB}" \
                    --build-arg BBB_BUILD_TAG="${BBB_BUILD_TAG}" \
                    --build-context src=./repos/bigbluebutton/bbb-graphql-actions \
                    mod/bbb-graphql-actions
                ;;
            graphql-server)
                build_and_push "bbb-docker-graphql-server:${TAG_BBB}" \
                    --build-arg BBB_BUILD_TAG="${BBB_BUILD_TAG}" \
                    --build-arg GRAPHQL_ENGINE_TAG="${HASURA_TAG}" \
                    --build-context src=./repos/bigbluebutton/bbb-graphql-server \
                    mod/bbb-graphql-server
                ;;
            graphql-middleware)
                build_and_push "bbb-docker-graphql-middleware:${TAG_BBB}" \
                    --build-arg BBB_BUILD_TAG="${BBB_BUILD_TAG}" \
                    --build-context src=./repos/bigbluebutton/bbb-graphql-middleware \
                    mod/bbb-graphql-middleware
                ;;
            nginx)
                build_and_push "bbb-docker-nginx:${TAG_BBB}-${TAG_PLAYBACK}-1.31" \
                    --build-arg BBB_BUILD_TAG="${BBB_BUILD_TAG}" \
                    --build-context src-learning-dashboard=./repos/bigbluebutton/bbb-learning-dashboard \
                    --build-context src-playback=./repos/bbb-playback \
                    --build-context src-html5=./repos/bigbluebutton/bigbluebutton-html5 \
                    mod/nginx
                ;;
            shared-notes)
                build_and_push "bbb-shared-notes-server:${TAG_BBB}" \
                    --build-context src=./repos/bigbluebutton/bbb-shared-notes-server \
                    mod/bbb-shared-notes-server
                ;;
            export-annotations)
                build_and_push "bbb-docker-bbb-export-annotations:${TAG_BBB}" \
                    --build-context src=./repos/bigbluebutton/bbb-export-annotations \
                    mod/bbb-export-annotations
                ;;
            recordings)
                build_and_push "bbb-docker-recordings:${TAG_BBB}" \
                    --build-arg BBB_BUILD_TAG="${BBB_BUILD_TAG}" \
                    --build-arg TAG_RECORDINGS="${TAG_BBB}" \
                    --build-arg TAG_BBB_PRESENTATION_VIDEO="5.1.0-rc.4" \
                    --build-context record-core=./repos/bigbluebutton/record-and-playback/core \
                    --build-context presentation=./repos/bigbluebutton/record-and-playback/presentation \
                    --build-context bbb-conf=./repos/bigbluebutton/bigbluebutton-config \
                    mod/recordings
                ;;
            freeswitch)
                build_and_push "bbb-docker-freeswitch:${TAG_FS}-${TAG_BBB}" \
                    --build-arg BBB_BUILD_TAG="${BBB_BUILD_TAG}" \
                    --build-context freeswitch=./repos/freeswitch \
                    --build-context build-files=./repos/bigbluebutton/build/packages-template/bbb-freeswitch-core \
                    --build-context fs-config=./repos/bigbluebutton/bbb-voice-conference/config/freeswitch/conf \
                    mod/freeswitch
                ;;
            *)
                echo "Unknown service: $svc" >&2
                exit 1
                ;;
        esac
        ;;

    retag)
        # ./scripts/build-and-publish-podman.sh retag <src_image> <dst_image>
        retag_and_push "$1" "$2"
        ;;

    *)
        echo "Usage:"
        echo "  $0 base-java"
        echo "  $0 shared [BBB_BUILD_TAG]"
        echo "  $0 service <svc> <TAG_BBB> <TAG_FS> <BBB_BUILD_TAG> [HASURA_TAG]"
        echo "  $0 retag <src_image> <dst_image>"
        exit 1
        ;;
esac
