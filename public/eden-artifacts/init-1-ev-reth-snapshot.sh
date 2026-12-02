#!/bin/bash
# Fail on any error
set -e

# Fail on any error in a pipeline
set -o pipefail

# Fail when using undeclared variables
set -u

log() {
	level="$1"
	message="$2"
	timestamp=$(date '+%Y-%m-%d %H:%M:%S')

	echo "📝 [${timestamp}] ${level}: ${message}"
}

# Both snapshot entrypoints are distributed standalone. Edit this script and copy it to its twin.
case "${0##*/}" in
init-1-ev-reth-snapshot.sh)
	snapshot_data_path=/root/reth
	snapshot_name_re='ev-reth-fullnode-data[^"]*\.tar\.lz4|evreth\.tar\.zst'
	snapshot_kind=ev-reth
	snapshot_init_id=init-1-snapshot-ev-reth
	snapshot_tmp=/tmp/ev-reth-snap.tar
	;;
init-2-ev-node-snapshot.sh)
	snapshot_data_path=/root/.evm
	snapshot_name_re='ev-node-fullnode-data[^"]*\.tar\.lz4|evnode\.tar\.zst'
	snapshot_kind=ev-node
	snapshot_init_id=init-2-snapshot-ev-node
	snapshot_tmp=/tmp/ev-node-snap.tar
	;;
*)
	echo "Run init-1-ev-reth-snapshot.sh or init-2-ev-node-snapshot.sh" >&2
	exit 1
	;;
esac

BASE_URL="${SNAPSHOT_BASE_URL}"

if [[ ! -f ${snapshot_data_path}/_created_by_init_script ]]; then
	apk add --no-cache lz4 zstd

	log "INIT" "Starting ${snapshot_kind} snapshot download and configuration (${snapshot_init_id})"

	log "INFO" "Fetching snapshot information"
	snapshot_metadata="${BASE_URL}/index.html"
	log "DOWNLOAD" "Fetching snapshot metadata from: ${snapshot_metadata}"

	if ! response=$(curl -fsSL "${snapshot_metadata}" 2>/dev/null); then
		log "ERROR" "Failed to fetch snapshot information from ${snapshot_metadata}"
		exit 1
	fi
	log "SUCCESS" "Snapshot metadata fetched successfully"

	# Extract snapshot name from HTML index. Two layouts are supported:
	# - legacy: a single ev-reth-fullnode-data.*.tar.lz4 or ev-node-fullnode-data.*.tar.lz4
	#   wrapped in one top-level directory
	# - current: newest-first <UTC timestamp>/evreth.tar.zst or evnode.tar.zst, unwrapped
	# simplify: SHA256SUMS is not checked; zstd's frame checksum catches corrupt downloads. Each init
	# container also picks the newest generation on its own, so a publish between the two index reads
	# could pair different generations. Upgrade path: verify SHA256SUMS and share the chosen generation.
	log "INFO" "Parsing snapshot information"
	if ! snapshot_name=$(echo "${response}" | grep -o -E "href=\"[^\"]*(${snapshot_name_re})\"" | head -n 1 | cut -d'"' -f2); then
		log "ERROR" "Failed to parse snapshot name from index"
		exit 1
	fi

	if [[ -z ${snapshot_name} || ${snapshot_name} == "null" ]]; then
		log "ERROR" "Snapshot name not found in response"
		exit 1
	fi

	log "SUCCESS" "Found snapshot: ${snapshot_name}"

	case "${snapshot_name}" in
	*.tar.zst) decompress="zstd -dc" strip=0 ;;
	*) decompress="lz4 -dc" strip=1 ;;
	esac

	# Download snapshot using curl
	log "DOWNLOAD" "Downloading snapshot from: ${BASE_URL}/${snapshot_name}"
	log "INFO" "This may take several minutes depending on your connection speed..."

	if ! curl -fL --progress-bar -o "${snapshot_tmp}" "${BASE_URL}/${snapshot_name}"; then
		log "ERROR" "Failed to download snapshot from ${BASE_URL}/${snapshot_name}"
		exit 1
	fi
	log "SUCCESS" "Snapshot downloaded successfully to ${snapshot_tmp}"

	log "INFO" "Extracting snapshot archive"
	# Use lz4 or zstd to decompress and pipe to tar (BusyBox compatible)
	if ! ${decompress} "${snapshot_tmp}" | tar -xvf - --strip-components="${strip}" -C "${snapshot_data_path}"; then
		log "ERROR" "Failed to extract snapshot archive"
		exit 1
	fi
	log "SUCCESS" "Snapshot extracted successfully"

	log "INFO" "Cleaning up temporary files"
	rm "${snapshot_tmp}"
	log "SUCCESS" "Temporary files cleaned up"

	log "SUCCESS" "${snapshot_init_id} completed"
	touch "${snapshot_data_path}/_created_by_init_script"

fi
