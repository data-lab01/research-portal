#!/bin/bash
#SBATCH --job-name=gpu-job
#SBATCH --partition=batch
#SBATCH --gres=gpu:1               # one GPU
#SBATCH --cpus-per-task=4
#SBATCH --mem=16G
#SBATCH --time=02:00:00
#SBATCH --output=%x-%j.out
##SBATCH --account=myproject

nvidia-smi
module load python/3.12
python -c "import torch; print('GPU:', torch.cuda.is_available() and torch.cuda.get_device_name(0))"
