% =========================================================================
% BENCHMARK: Hypercomplex QR Factorization (Factorization Only)
% =========================================================================
% Description:
%   This script times the QR factorization alone (without watermark
%   embedding or reconstruction of the marked image) for the colour host
%   images used in the watermarking experiment, and compares the
%   abtessarine toolbox with three quaternion implementations:
%
%     1) SP-QR: the structure-preserving quaternion QR of Jia et al. (2018)
%        used as baseline in the watermarking experiment (example3).
%     2) QTFM:  the QR factorization of the Quaternion Toolbox for MATLAB
%        (independent implementation), if available.
%     3) LAPACK on the complex adjoint: MATLAB's built-in QR (LAPACK)
%        applied to the 2M x 2N complex adjoint matrix
%            chi(Q) = [C1, C2; -conj(C2), conj(C1)],
%        with C1 = s + x*1i and C2 = y + z*1i. This reference does not
%        preserve the quaternion structure of the factors, but its cost is
%        a lower bound for any quaternion QR that relies on optimized
%        routines applied to the doubled complex representation.
%
% Key Mathematical Concept:
%   For alpha < 0, the toolbox computes two complex QR factorizations of
%   size M x N, whereas the complex adjoint requires one complex QR
%   factorization of size 2M x 2N. Since the cost of a Householder QR
%   factorization (including the explicit formation of Q) grows as N^3,
%   the theoretical ratio between both approaches is 8/2 = 4. Comparing
%   the toolbox with the LAPACK adjoint reference therefore isolates the
%   speedup due to the choice of algebra, while comparing the LAPACK
%   adjoint reference with SP-QR isolates the effect of the implementation.
%
% Output:
%   Mean and standard deviation of the runtimes over repeated runs,
%   speedups, relative reconstruction errors ||X - QR|| / ||X|| and
%   unitarity errors ||Q^H Q - I|| / sqrt(n). Results are also saved to
%   'benchmark_qr_results.mat'.
%
% Requirements:
%   abtessarine toolbox and QTFM in the MATLAB path. The host image
%   'Autumn_Forest.jpg' is read from the MATLAB path or, if it is not found
%   there, from the 'examples' folder of the toolbox.
% =========================================================================

clear; clc; close all;

disp('===================================================================');
disp('   [HYPERCOMPLEX QR FACTORIZATION: RUNTIME AND ACCURACY BENCHMARK] ');
disp('===================================================================');

% -------------------------------------------------------------------------
% 1. Experimental Parameters
% -------------------------------------------------------------------------
alpha_val   = -1;                      % Same algebra as example3_watermarked.m
beta_val    = 1;
resolutions = [256, 512, 1024, 2048];  % Spatial scaling vector
n_rep       = 5;                       % Repetitions per method and size
n_rep_slow  = 3;                       % Repetitions for the slow baselines at the largest size
qtfm_max_res = 1024;                   % Largest size for the QTFM QR (set to 2048 if time allows)

setabtessarine(alpha_val, beta_val);

% -------------------------------------------------------------------------
% 2. Software Environment
% -------------------------------------------------------------------------
fprintf('\n-> Software environment\n');
fprintf('   MATLAB  : %s\n', version);
blas_info = version('-blas');
lapack_info = version('-lapack');
fprintf('   BLAS    : %s\n', strtrim(blas_info));
fprintf('   LAPACK  : %s\n', strtrim(lapack_info));
fprintf('   Threads : %d\n', maxNumCompThreads);
fprintf('   Platform: %s\n\n', computer);

% -------------------------------------------------------------------------
% 3. Load Host Image
% -------------------------------------------------------------------------
I_host_base = im2double(load_benchmark_image('Autumn_Forest.jpg'));

% -------------------------------------------------------------------------
% 4. Availability of the QTFM QR Factorization
% -------------------------------------------------------------------------
Qtest = quaternion(zeros(8), rand(8), rand(8), rand(8));
try
    [~, ~] = qr(Qtest);
    has_qtfm_qr = true;
    disp('-> QTFM QR factorization detected.');
catch
    has_qtfm_qr = false;
    disp('-> QTFM QR factorization not available: this baseline is skipped.');
end

% -------------------------------------------------------------------------
% 5. Warm-up Phase
% -------------------------------------------------------------------------
disp('-> Warming up MATLAB JIT compiler and LAPACK/BLAS engine...');
dummy_H = abtessarine(zeros(64), rand(64), rand(64), rand(64));
[~, ~] = qr(dummy_H);
dummy_Q = quaternion(zeros(64), rand(64), rand(64), rand(64));
[~, ~] = sp_qr_jia(dummy_Q);
[~, ~] = qr(adjoint_matrix(dummy_Q));
if has_qtfm_qr
    [~, ~] = qr(dummy_Q);
end
pause(1);
disp('-> Warm-up complete.');
disp(' ');

% -------------------------------------------------------------------------
% 6. Main Benchmark Loop
% -------------------------------------------------------------------------
nR = numel(resolutions);
T_mean = nan(nR, 4);   T_std = nan(nR, 4);     % Columns: Tess | SP-QR | QTFM | Adjoint
E_rec  = nan(nR, 4);   E_uni = nan(nR, 4);
names  = {'Tessarine', 'SP-QR', 'QTFM', 'LAPACK adj.'};

for r_idx = 1:nR
    res = resolutions(r_idx);
    fprintf('-> Resolution %d x %d\n', res, res);

    I_host = imresize(I_host_base, [res, res]);
    R_h = I_host(:,:,1);  G_h = I_host(:,:,2);  B_h = I_host(:,:,3);

    H_tess = abtessarine(zeros(res), R_h, G_h, B_h);
    H_quat = quaternion(zeros(res), R_h, G_h, B_h);
    H_adj  = adjoint_matrix(H_quat);

    reps      = n_rep;
    reps_slow = n_rep;
    if res == max(resolutions)
        reps_slow = n_rep_slow;
    end

    % --- 6.1 Tessarine QR (abtessarine toolbox) --------------------------
    t = zeros(1, reps);
    for k = 1:reps
        t0 = tic;  [Q_t, R_t] = qr(H_tess);  t(k) = toc(t0);
    end
    T_mean(r_idx,1) = mean(t);  T_std(r_idx,1) = std(t);
    E_rec(r_idx,1) = norm(H_tess - Q_t*R_t, 'fro') / norm(H_tess, 'fro');
    E_uni(r_idx,1) = norm(Q_t'*Q_t - abteye(size(Q_t,2)), 'fro') / sqrt(size(Q_t,2));
    clear Q_t R_t
    fprintf('   %-12s %10.4f s\n', names{1}, T_mean(r_idx,1));

    % --- 6.2 SP-QR (Jia et al., 2018) ------------------------------------
    t = zeros(1, reps_slow);
    for k = 1:reps_slow
        t0 = tic;  [Q_q, R_q] = sp_qr_jia(H_quat);  t(k) = toc(t0);
    end
    T_mean(r_idx,2) = mean(t);  T_std(r_idx,2) = std(t);
    E_rec(r_idx,2) = qnorm(H_quat - Q_q*R_q) / qnorm(H_quat);
    E_uni(r_idx,2) = qunit_err(Q_q);
    clear Q_q R_q
    fprintf('   %-12s %10.4f s\n', names{2}, T_mean(r_idx,2));

    % --- 6.3 QTFM QR -----------------------------------------------------
    if has_qtfm_qr && res <= qtfm_max_res
        t = zeros(1, reps_slow);
        for k = 1:reps_slow
            t0 = tic;  [Q_f, R_f] = qr(H_quat);  t(k) = toc(t0);
        end
        T_mean(r_idx,3) = mean(t);  T_std(r_idx,3) = std(t);
        E_rec(r_idx,3) = qnorm(H_quat - Q_f*R_f) / qnorm(H_quat);
        E_uni(r_idx,3) = qunit_err(Q_f);
        clear Q_f R_f
        fprintf('   %-12s %10.4f s\n', names{3}, T_mean(r_idx,3));
    end

    % --- 6.4 LAPACK QR on the complex adjoint ----------------------------
    t = zeros(1, reps);
    for k = 1:reps
        t0 = tic;  [Q_a, R_a] = qr(H_adj);  t(k) = toc(t0);
    end
    T_mean(r_idx,4) = mean(t);  T_std(r_idx,4) = std(t);
    E_rec(r_idx,4) = norm(H_adj - Q_a*R_a, 'fro') / norm(H_adj, 'fro');
    E_uni(r_idx,4) = norm(Q_a'*Q_a - eye(size(Q_a,2)), 'fro') / sqrt(size(Q_a,2));
    clear Q_a R_a
    fprintf('   %-12s %10.4f s\n\n', names{4}, T_mean(r_idx,4));

    pause(2);                          % Thermal cooldown between sizes
end

% -------------------------------------------------------------------------
% 7. Results
% -------------------------------------------------------------------------
fprintf('==========================================================================================\n');
fprintf(' QR FACTORIZATION RUNTIMES (s), mean +/- std over repeated runs\n');
fprintf('==========================================================================================\n');
fprintf(' %-9s | %-19s | %-19s | %-19s | %-19s\n', 'Res', names{:});
fprintf('------------------------------------------------------------------------------------------\n');
for r_idx = 1:nR
    fprintf(' %4dx%-4d |', resolutions(r_idx), resolutions(r_idx));
    for c = 1:4
        fprintf(' %8.4f +/- %-6.4f |', T_mean(r_idx,c), T_std(r_idx,c));
    end
    fprintf('\n');
end

fprintf('\n==========================================================================================\n');
fprintf(' SPEEDUPS\n');
fprintf('   Algebra        : LAPACK adj. / Tessarine   (theoretical value: 4)\n');
fprintf('   Implementation : SP-QR / LAPACK adj.\n');
fprintf('==========================================================================================\n');
fprintf(' %-9s | %-12s | %-12s | %-12s | %-14s\n', 'Res', 'SP-QR/Tess', 'QTFM/Tess', 'Algebra', 'Implementation');
fprintf('------------------------------------------------------------------------------------------\n');
for r_idx = 1:nR
    fprintf(' %4dx%-4d | %11.2fx | %11.2fx | %11.2fx | %13.2fx\n', resolutions(r_idx), resolutions(r_idx), ...
        T_mean(r_idx,2)/T_mean(r_idx,1), T_mean(r_idx,3)/T_mean(r_idx,1), ...
        T_mean(r_idx,4)/T_mean(r_idx,1), T_mean(r_idx,2)/T_mean(r_idx,4));
end

fprintf('\n==========================================================================================\n');
fprintf(' ACCURACY: ||X - QR||/||X||  and  ||Q^H Q - I||/sqrt(n)\n');
fprintf('==========================================================================================\n');
fprintf(' %-9s | %-21s | %-21s | %-21s | %-21s\n', 'Res', names{:});
fprintf('------------------------------------------------------------------------------------------\n');
for r_idx = 1:nR
    fprintf(' %4dx%-4d |', resolutions(r_idx), resolutions(r_idx));
    for c = 1:4
        fprintf(' %9.2e  %9.2e |', E_rec(r_idx,c), E_uni(r_idx,c));
    end
    fprintf('\n');
end

save('benchmark_qr_results.mat', 'resolutions', 'names', 'T_mean', 'T_std', ...
     'E_rec', 'E_uni', 'n_rep', 'n_rep_slow', 'alpha_val', 'beta_val', ...
     'blas_info', 'lapack_info');
fprintf('\n-> Results saved to benchmark_qr_results.mat\n');


% =========================================================================
% Local functions
% =========================================================================
function Mc = adjoint_matrix(Q)
% Complex adjoint (2M x 2N) of a quaternion matrix Q = s + x*i + y*j + z*k.
    C1 = complex(double(s(Q)), double(x(Q)));
    C2 = complex(double(y(Q)), double(z(Q)));
    Mc = [C1, C2; -conj(C2), conj(C1)];
end

function n = qnorm(Q)
% Frobenius norm of a quaternion matrix (over its four components).
    n = sqrt(norm(double(s(Q)),'fro')^2 + norm(double(x(Q)),'fro')^2 + ...
             norm(double(y(Q)),'fro')^2 + norm(double(z(Q)),'fro')^2);
end

function e = qunit_err(Q)
% Unitarity error ||Q^H Q - I||_F / sqrt(n) of a quaternion matrix.
    G = Q' * Q;
    n = size(G, 2);
    e = sqrt(norm(double(s(G)) - eye(n),'fro')^2 + norm(double(x(G)),'fro')^2 + ...
             norm(double(y(G)),'fro')^2 + norm(double(z(G)),'fro')^2) / sqrt(n);
end

function [Qq, Rq] = sp_qr_jia(Q)
% Structure-preserving quaternion QR decomposition (Jia et al., 2018).
% Each step applies a quaternion Householder reflection, written in the
% complex adjoint representation as I - 2*u*u' - 2*v*v', with v = J*conj(u).
% The reflection vector is built from the full leading quaternion entry of
% the working column, so that the whole column below the diagonal is
% annihilated and the triangular structure of R is preserved.
    [m, n] = size(Q);
    C1 = complex(double(s(Q)), double(x(Q)));
    C2 = complex(double(y(Q)), double(z(Q)));
    Mc = [C1, C2; -conj(C2), conj(C1)];
    Rc = Mc;
    Qc = eye(2*m);
    for k = 1:n
        idx1 = k:m;
        idx2 = m+k:2*m;
        idx = [idx1, idx2];
        col1 = k:n;
        col2 = n+k:2*n;
        cols = [col1, col2];
        x_vec = Rc(idx, k);
        alpha = norm(x_vec);
        if alpha > 1e-14
            % The leading quaternion entry of the column is stored in the
            % two positions 1 and L+1 of x_vec (complex adjoint layout).
            L = length(idx1);
            q1 = sqrt(abs(x_vec(1))^2 + abs(x_vec(L+1))^2);
            u = x_vec;
            if q1 == 0
                u(1) = u(1) + alpha;
            else
                u(1)   = u(1)   + alpha * x_vec(1)   / q1;
                u(L+1) = u(L+1) + alpha * x_vec(L+1) / q1;
            end
            u = u / norm(u);
            u1 = u(1:L);
            u2 = u(L+1:end);
            v = [conj(u2); -conj(u1)];
            subR = Rc(idx, cols);
            subR = subR - 2 * u * (u' * subR) - 2 * v * (v' * subR);
            Rc(idx, cols) = subR;
            subQ = Qc(:, idx);
            subQ = subQ - 2 * (subQ * u) * u' - 2 * (subQ * v) * v';
            Qc(:, idx) = subQ;
        end
    end
    R1 = Rc(1:n, 1:n); R2 = Rc(1:n, n+1:2*n);
    Rq = quaternion(real(R1), imag(R1), real(R2), imag(R2));
    Q1 = Qc(1:m, 1:n); Q2 = Qc(1:m, m+1:m+n);
    Qq = quaternion(real(Q1), imag(Q1), real(Q2), imag(Q2));
end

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
