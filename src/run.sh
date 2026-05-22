#!/usr/bin/env bash

set -exo pipefail

main() {
    dx-download-all-inputs --parallel

    MSISENSOR_BIN="$(command -v msisensor-pro)"

    if ldd "${MSISENSOR_BIN}" 2>/dev/null | grep -q 'libhts.so.3 => not found'; then
        # Search common system locations, the binary's sibling lib dir, and any
        # library dirs provided by linked assets under /home/dnanexus/asset
        for candidate_dir in \
        "$(dirname "${MSISENSOR_BIN}")/../lib" \
        /usr/local/lib \
        /usr/lib/x86_64-linux-gnu \
        /usr/lib \
        /lib/x86_64-linux-gnu \
        /lib \
        /home/dnanexus/asset \
        /home/dnanexus/asset/lib \
        $(printf '%s\n' /home/dnanexus/asset/*/lib 2>/dev/null); do
            if [[ -z "${candidate_dir}" ]]; then
                continue
            fi
            if [[ -f "${candidate_dir}/libhts.so.3" ]]; then
                export LD_LIBRARY_PATH="${candidate_dir}:${LD_LIBRARY_PATH:-}"
                break
            fi
        done
    fi

    if ldd "${MSISENSOR_BIN}" 2>/dev/null | grep -q 'libhts.so.3 => not found'; then
        echo "ERROR: libhts.so.3 not found for msisensor-pro. Ensure the asset includes HTSlib runtime libraries." >&2
        exit 1
    fi

    OUTPUT_DIR=/home/dnanexus/out
    WORK_DIR=/home/dnanexus/work
    OUTPUT_PREFIX="${WORK_DIR}/${tumor_bam_name}"
    SAMPLE_STEM="${tumor_bam_name%_markdup.bam}"
    SAMPLE_STEM="${SAMPLE_STEM%.bam}"
    SAMPLE_STEM="${SAMPLE_STEM%.cram}"
    mkdir -p "${OUTPUT_DIR}" "${WORK_DIR}"

    TUMOR_BAM_DIR="$(dirname "${tumor_bam_path}")"
    TUMOR_BAM_INDEX_LINK="${TUMOR_BAM_DIR}/${tumor_bam_name}.bai"
    ln -sf "${tumor_bam_bai_path}" "${TUMOR_BAM_INDEX_LINK}"
    touch "${TUMOR_BAM_INDEX_LINK}"

    if [[ ! -f "${TUMOR_BAM_INDEX_LINK}" ]]; then
        echo "ERROR: BAM index could not be placed next to the BAM input" >&2
        exit 1
    fi

    CMD=(msisensor-pro pro -d "${msites_file_path}" -t "${tumor_bam_path}" -o "${OUTPUT_PREFIX}")

    # Calculate threads to use based on input and system limits
    # Get the number of CPU cores available in the system
    available_cores=$(nproc)
    # Use the minimum of requested threads and available cores to avoid overloading the system
    CMD+=( -b "${available_cores}" )

    if [[ -n "${reference:-}" ]]; then
        CMD+=( -g "${reference_path}" )
    fi

    if [[ -n "${coverage:-}" ]]; then
        CMD+=( -c "${coverage}" )
    fi

    if [[ "${output_homopolymer_only:-false}" == "true" ]]; then
        CMD+=( -x 1 )
    fi

    if [[ "${output_microsatellite_only:-false}" == "true" ]]; then
        CMD+=( -y 1 )
    fi

    if [[ "${output_zero_coverage:-true}" == "false" ]]; then
        CMD+=( -0 0 )
    fi

    echo "Running: ${CMD[*]}"
    "${CMD[@]}"

    # Stage outputs in DNAnexus expected structure:
    # /home/dnanexus/out/<output_name>/<file>
    stage_output_file() {
        local output_name="$1"
        local source_file="$2"
        local staged_name="$3"

        if [[ -z "${staged_name}" ]]; then
            staged_name="$(basename "${source_file}")"
        fi

        if [[ ! -f "${source_file}" ]]; then
            return
        fi

        mkdir -p "${OUTPUT_DIR}/${output_name}"
        cp "${source_file}" "${OUTPUT_DIR}/${output_name}/${staged_name}"
    }

    if [[ -f "${OUTPUT_PREFIX}" ]]; then
        stage_output_file "msi_score" "${OUTPUT_PREFIX}" "${SAMPLE_STEM}.txt"
    fi

    if [[ -f "${OUTPUT_PREFIX}_all" ]]; then
        stage_output_file "msi_all_sites" "${OUTPUT_PREFIX}_all" "${SAMPLE_STEM}_all.txt"
    fi

    if [[ -f "${OUTPUT_PREFIX}_unstable" ]]; then
        stage_output_file "msi_unstable_sites" "${OUTPUT_PREFIX}_unstable" "${SAMPLE_STEM}_unstable.txt"
    fi

    if [[ -f "${OUTPUT_PREFIX}_dis" ]]; then
        stage_output_file "distribution_file" "${OUTPUT_PREFIX}_dis" "${SAMPLE_STEM}_dis.txt"
    fi

    dx-upload-all-outputs --parallel
}
