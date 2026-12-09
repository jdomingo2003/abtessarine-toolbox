% =========================================================================
% CONVERGENCE STUDY: Iterative Low-Rank In-painting (Stopping Rule)
% =========================================================================
% Description:
%   This script studies the convergence of the iterative low-rank
%   approximation (hard-impute) in-painting algorithm used in the
%   in-painting experiments, in order to justify the number of iterations
%   adopted for each proportion of missing pixels (5, 10 and 15 iterations
%   for 5%, 10% and 20% of missing data, respectively).
%
%   For each missing-data scenario, the algorithm is run for a large number
%   of iterations and, at every iteration t, the following quantities are
%   recorded:
%     - Relative change between consecutive iterates:
%           ||Z_t - Z_{t-1}||_F / ||Z_{t-1}||_F
%     - PSNR of the reconstructed image (all pixels, as in the paper).
%     - PSNR computed over the missing pixels only.
%
%   The algorithm, the image, the mask and the algebra parameters are the
%   same as in example12_inpainting_Autumn_Forest.m. The study is carried
%   out with the tessarine implementation; the quaternion implementation
%   follows the same iterative scheme. The image is read from the MATLAB
%   path or, if it is not found there, from the 'examples' folder of the
%   toolbox.
%
% Output:
%   A table per scenario and a summary comparing the values reached at the
%   adopted number of iterations with those reached at the last iteration.
%   Results are saved to 'convergence_inpainting_results.mat'.
% =========================================================================

clear; clc; close all;

disp('===================================================================');
disp('   [IN-PAINTING CONVERGENCE STUDY: STOPPING RULE]                  ');
disp('===================================================================');

% -------------------------------------------------------------------------
% 1. Experimental Parameters
% -------------------------------------------------------------------------
alpha_val     = -1;                 % Same algebra as the in-painting experiments
beta_val      = 1.5;
missing_rates = [0.05, 0.10, 0.20];
iters_paper   = [5, 10, 15];        % Iterations adopted in the paper
rank_ks       = [50];               % Truncation ranks to study (e.g., [50, 150])
max_iters     = 30;                 % Iterations run in this study

setabtessarine(alpha_val, beta_val);

% -------------------------------------------------------------------------
% 2. Load Image (native resolution, as in example12)
% -------------------------------------------------------------------------
I_raw = load_benchmark_image('Autumn_Forest.jpg');
I_rgb = im2double(I_raw);
[M, N, ~] = size(I_rgb);
R = I_rgb(:,:,1); G = I_rgb(:,:,2); B = I_rgb(:,:,3);
fprintf('-> Image resolution: %d x %d\n\n', M, N);

% -------------------------------------------------------------------------
% 3. Main Loop
% -------------------------------------------------------------------------
nS = numel(missing_rates);  nK = numel(rank_ks);
RelChange = nan(nS, nK, max_iters);
PSNR_all  = nan(nS, nK, max_iters);
PSNR_miss = nan(nS, nK, max_iters);

for s_idx = 1:nS
    current_missing = missing_rates(s_idx);
    rng(42);                                   % Same mask as in the paper
    Mask = rand(M, N) > current_missing;
    Miss = ~Mask;
    Miss3 = repmat(Miss, [1 1 3]);

    for k_idx = 1:nK
        rank_k = rank_ks(k_idx);
        fprintf('==============================================================\n');
        fprintf(' Missing rate = %.0f%% | k = %d | adopted iterations = %d\n', ...
                current_missing*100, rank_k, iters_paper(s_idx));
        fprintf('==============================================================\n');
        fprintf('  iter | rel. change | PSNR all (dB) | PSNR missing (dB)\n');
        fprintf('--------------------------------------------------------------\n');

        Z_rec = abtessarine(zeros(M,N), R .* Mask, G .* Mask, B .* Mask);

        for iter = 1:max_iters
            Z_prev = Z_rec;

            [U_k, S_k, V_k] = svds(Z_rec, rank_k);
            Z_low = U_k * S_k * V_k';

            % Data consistency enforcement (same as example12)
            Z_rec.B = R .* Mask + Z_low.B .* Miss;
            Z_rec.C = G .* Mask + Z_low.C .* Miss;
            Z_rec.D = B .* Mask + Z_low.D .* Miss;

            RelChange(s_idx,k_idx,iter) = norm(Z_rec - Z_prev, 'fro') / norm(Z_prev, 'fro');

            I_rec = cat(3, max(0, min(1, Z_rec.B)), max(0, min(1, Z_rec.C)), ...
                           max(0, min(1, Z_rec.D)));
            err = (I_rgb - I_rec).^2;
            PSNR_all(s_idx,k_idx,iter)  = 10 * log10(1 / mean(err(:)));
            PSNR_miss(s_idx,k_idx,iter) = 10 * log10(1 / mean(err(Miss3)));

            marker = '';
            if iter == iters_paper(s_idx), marker = '  <-- adopted'; end
            fprintf('  %4d | %11.3e | %13.4f | %17.4f%s\n', iter, ...
                RelChange(s_idx,k_idx,iter), PSNR_all(s_idx,k_idx,iter), ...
                PSNR_miss(s_idx,k_idx,iter), marker);
        end
        clear U_k S_k V_k Z_low Z_prev
        fprintf('\n');
    end
end

% -------------------------------------------------------------------------
% 4. Summary
% -------------------------------------------------------------------------
fprintf('====================================================================================\n');
fprintf(' SUMMARY: values at the adopted iteration (t*) vs. last iteration (t = %d)\n', max_iters);
fprintf('====================================================================================\n');
fprintf(' Missing |   k  | t* | rel. change(t*) | PSNR all: t* / last | PSNR miss: t* / last\n');
fprintf('------------------------------------------------------------------------------------\n');
for s_idx = 1:nS
    t_star = iters_paper(s_idx);
    for k_idx = 1:nK
        fprintf('  %4.0f%%  | %4d | %2d |   %11.3e   |  %7.3f / %7.3f   |  %7.3f / %7.3f\n', ...
            missing_rates(s_idx)*100, rank_ks(k_idx), t_star, ...
            RelChange(s_idx,k_idx,t_star), ...
            PSNR_all(s_idx,k_idx,t_star),  PSNR_all(s_idx,k_idx,max_iters), ...
            PSNR_miss(s_idx,k_idx,t_star), PSNR_miss(s_idx,k_idx,max_iters));
    end
end

save('convergence_inpainting_results.mat', 'missing_rates', 'iters_paper', ...
     'rank_ks', 'max_iters', 'RelChange', 'PSNR_all', 'PSNR_miss', ...
     'alpha_val', 'beta_val');
fprintf('\n-> Results saved to convergence_inpainting_results.mat\n');


% =========================================================================
% Local functions
% =========================================================================
function I = load_benchmark_image(name)
% Loads a benchmark image from the MATLAB path or, if it is not found there,
% from the 'examples' folder of the toolbox (sibling of the 'tests' folder).
    [~, base] = fileparts(name);
    script_dir = fileparts(mfilename('fullpath'));
    candidates = {name, [base '.png'], ...
                  fullfile(script_dir, '..', 'examples', name), ...
                  fullfile(script_dir, '..', 'examples', [base '.png'])};
    for c = 1:numel(candidates)
        if exist(candidates{c}, 'file')
            I = imread(candidates{c});
            return;
        end
    end
    error('Image %s not found in the MATLAB path or in the examples folder.', name);
end
