#!/bin/bash
#SBATCH --job-name=container-job
#SBATCH --partition=batch
#SBATCH --cpus-per-task=2
#SBATCH --mem=4G
#SBATCH --time=01:00:00
#SBATCH --output=%x-%j.out
##SBATCH --account=myproject

# the first run downloads the image (into /scratch/$USER/.apptainer); later runs reuse it.
# To keep an image: apptainer pull r-4.5.sif docker://rocker/r-ver:4.5  then: apptainer exec r-4.5.sif ...
apptainer exec docker://rocker/r-ver:4.5 Rscript -e 'print(R.version.string); print(summary(rnorm(1000)))'
