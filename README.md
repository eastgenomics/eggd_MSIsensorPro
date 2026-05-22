<!-- dx-header -->
# MSIsensor-pro (DNAnexus Platform App)
This DNAnexus app runs the MSIsensor-pro `pro` workflow for tumor-only MSI detection. It wraps the asset-built `msisensor-pro` binary and uses typed DNAnexus inputs so the command is composed for you.

## What does this app do?
Runs `msisensor-pro pro` for a tumor sample, producing the main MSI summary plus the supporting `*_all`, `*_unstable`, and `*_dis` files.

## What are the typical use cases for this app?
- Tumor-only MSI analysis from a BAM or CRAM file.
- Standardized MSI result generation for downstream review or baseline building.

## What are the inputs?
- `msites_file` (file, required): microsatellites/homopolymers file used by `pro`.
- `tumor_bam` (file, required): tumor BAM or CRAM input.
- `tumor_bam_bai` (file, required): BAM index that must be provided alongside `tumor_bam` so `msisensor-pro` can find it.
- `reference` (file, optional): reference FASTA, required if `tumor_bam` is CRAM.
- `coverage` (int, optional, default `15`): coverage threshold passed as `-c`.
- `instability_threshold` (float, optional, default `0.1`): threshold passed as `-i`.
- `output_zero_coverage` (boolean, optional, default `true`): sets `-0 0` to include zero coverage sites in the output; if false, sets `-0 1` to exclude them.
- `output_homopolymer_only` (boolean, optional, default `false`): sets `-x 1`.
- `output_microsatellite_only` (boolean, optional, default `false`): sets `-y 1`.

### Formatting requirements
- File inputs should be provided as DNAnexus file inputs (for example `-i tumor_bam=file-XXXX`); DNAnexus downloads them before the run.
- BAM inputs should include a matching `.bai` index via `tumor_bam_bai`.
- BAM/CRAM inputs should be indexed. If the input is CRAM, provide `reference` as well.

## What are the outputs?
- `output_file`: the main pro result file, written to `/home/dnanexus/out/<tumor_bam_name>`.
- `output_all`: the `*_all` file with all sites, using the same BAM-based prefix.
- `output_unstable`: the `*_unstable` file with only unstable sites, using the same BAM-based prefix.
- `output_dis`: the `*_dis` file with microsatellite instability sites, using the same BAM-based prefix.

## How to run this app from command line?
Replace `file-XXXX` placeholders with actual DNAnexus file IDs or uploaded files.

```bash
dx run msisensor-pro-app \
  -i msites_file=file-XXXX \
  -i tumor_bam=file-YYYY \
  -i tumor_bam_bai=file-ZZZZ \
  -i reference=file-WWWW \
  -i coverage=15 \
  -i output_homopolymer_only=false \
  -i output_microsatellite_only=false \
  -i output_zero_coverage=true \
  --instance-type mem2_ssd1_x4 \
  --brief
```

## Recommended instance type
- For panel/exome runs, `mem2_ssd1_x4` is usually sufficient.
- For whole-genome analyses, increase memory and CPU depending on coverage and parallelism.

## Notes
- The app depends on the asset record id in `dxapp.json`.
- The runner uses `dx-download-all-inputs` at the start and `dx-upload-all-outputs` at the end.

