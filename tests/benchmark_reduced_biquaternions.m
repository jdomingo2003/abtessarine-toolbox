% =========================================================================
% BENCHMARK: Toolbox vs. Direct Reduced Biquaternion Implementation
% =========================================================================
% Description:
%   Reduced biquaternions (Pei et al.), also called reduced quaternions
%   (Gai et al.), are the commutative algebra with i^2 = k^2 = -1, j^2 = 1
%   and ij = ji = k. They coincide with the (alpha,beta)-tessarine algebra
%   for alpha = -1 and beta = 1. The SVD and QR factorizations of reduced
%   biquaternion matrices proposed in the literature use the idempotent
%   elements e1 = (1 + j)/2 and e2 = (1 - j)/2 to split the matrix into two
%   complex matrices of the original size, which are factorized
%   independently.
%
%   This script compares the abtessarine toolbox (alpha = -1, beta = 1)
%   with a direct, hand-written implementation of this reduced
%   biquaternion approach, which calls the same LAPACK routines without the
%   object-oriented layer of the toolbox. The comparison therefore measures
%   the overhead introduced by the toolbox with respect to a minimal
%   reduced biquaternion implementation, and checks that both give the same
%   results.
%
% Output:
%   Mean runtimes over repeated runs for the full SVD and the QR
%   factorization, the ratio between both implementations, and the
%   relative difference between their singular values and reconstructions.
%   Results are saved to 'benchmark_reduced_biquaternions_results.mat'.
% =========================================================================

clear; clc;
rng(2026);

disp('===================================================================');
disp('   [TOOLBOX vs. DIRECT REDUCED BIQUATERNION IMPLEMENTATION]        ');
disp('===================================================================');

setabtessarine(-1, 1);                 % Reduced biquaternions
sizes = [256, 512, 1024, 2048];
n_rep = 5;

fprintf('\n-> MATLAB %s | Threads: %d\n\n', version, maxNumCompThreads);

% Warm-up
W = abtessarine(rand(64), rand(64), rand(64), rand(64));
[~, ~, ~] = svd(W);  [~, ~] = qr(W);
[~, ~, ~] = rb_svd(rand(64), rand(64), rand(64), rand(64));
[~, ~] = rb_qr(rand(64), rand(64), rand(64), rand(64));

nS = numel(sizes);
T = zeros(nS, 4);  Tsd = zeros(nS, 4);   % SVD toolbox | SVD direct | QR toolbox | QR direct
Diff_sv = zeros(nS, 1);  Diff_qr = zeros(nS, 1);

for s_idx = 1:nS
    N = sizes(s_idx);
    A = randn(N); B = randn(N); C = randn(N); D = randn(N);
    X = abtessarine(A, B, C, D);

    t = zeros(4, n_rep);
    for r = 1:n_rep
        t0 = tic; [U1, S1, V1] = svd(X);            t(1,r) = toc(t0);
        t0 = tic; [Us, Ss, Vs] = rb_svd(A, B, C, D); t(2,r) = toc(t0);
        t0 = tic; [Q1, R1] = qr(X);                 t(3,r) = toc(t0);
        t0 = tic; [Qs, Rs] = rb_qr(A, B, C, D);     t(4,r) = toc(t0);
    end
    T(s_idx,:) = mean(t, 2).';  Tsd(s_idx,:) = std(t, 0, 2).';

    % Same results: compare singular values and QR reconstructions
    sv_tb = sort([diag(S1.A) + diag(S1.C); diag(S1.A) - diag(S1.C)], 'descend');
    sv_rb = sort([diag(Ss{1}); diag(Ss{2})], 'descend');
    Diff_sv(s_idx) = norm(sv_tb - sv_rb) / norm(sv_rb);
    Xq = Q1 * R1;
    [Ar, Br, Cr, Dr] = rb_merge(Qs{1}*Rs{1}, Qs{2}*Rs{2});
    Diff_qr(s_idx) = sqrt(norm(Xq.A-Ar,'fro')^2 + norm(Xq.B-Br,'fro')^2 + ...
                          norm(Xq.C-Cr,'fro')^2 + norm(Xq.D-Dr,'fro')^2) / norm(X, 'fro');
    clear U1 S1 V1 Us Ss Vs Q1 R1 Qs Rs Xq
    fprintf('-> %d x %d done\n', N, N);
end

fprintf('\n==========================================================================================\n');
fprintf(' RUNTIMES (s), mean +/- std over %d runs\n', n_rep);
fprintf('==========================================================================================\n');
fprintf(' N     | SVD toolbox       | SVD direct RB     | ratio | QR toolbox        | QR direct RB      | ratio\n');
for s_idx = 1:nS
    fprintf(' %-5d | %7.4f +/- %6.4f | %7.4f +/- %6.4f | %5.2f | %7.4f +/- %6.4f | %7.4f +/- %6.4f | %5.2f\n', ...
        sizes(s_idx), T(s_idx,1), Tsd(s_idx,1), T(s_idx,2), Tsd(s_idx,2), T(s_idx,1)/T(s_idx,2), ...
        T(s_idx,3), Tsd(s_idx,3), T(s_idx,4), Tsd(s_idx,4), T(s_idx,3)/T(s_idx,4));
end
fprintf('\n Relative difference between both implementations:\n');
fprintf(' N     | singular values | QR reconstruction\n');
for s_idx = 1:nS
    fprintf(' %-5d | %15.2e | %17.2e\n', sizes(s_idx), Diff_sv(s_idx), Diff_qr(s_idx));
end

save('benchmark_reduced_biquaternions_results.mat', 'sizes', 'T', 'Tsd', 'Diff_sv', 'Diff_qr', 'n_rep');
fprintf('\n-> Results saved to benchmark_reduced_biquaternions_results.mat\n');


% =========================================================================
% Local functions: direct reduced biquaternion implementation
% =========================================================================
function [Xs, Xd] = rb_split(A, B, C, D)
% Idempotent decomposition X = Xs*e1 + Xd*e2, e1 = (1+j)/2, e2 = (1-j)/2,
% for X = (A + B*i) + (C + D*i)*j.
    Xs = complex(A + C, B + D);
    Xd = complex(A - C, B - D);
end

function [A, B, C, D] = rb_merge(Xs, Xd)
% Inverse of rb_split.
    P = (Xs + Xd) / 2;   Mn = (Xs - Xd) / 2;
    A = real(P);  B = imag(P);  C = real(Mn);  D = imag(Mn);
end

function [U, S, V] = rb_svd(A, B, C, D)
% SVD of a reduced biquaternion matrix via two complex SVDs.
    [Xs, Xd] = rb_split(A, B, C, D);
    [U{1}, S{1}, V{1}] = svd(Xs);
    [U{2}, S{2}, V{2}] = svd(Xd);
end

function [Q, R] = rb_qr(A, B, C, D)
% QR factorization of a reduced biquaternion matrix via two complex QRs.
    [Xs, Xd] = rb_split(A, B, C, D);
    [Q{1}, R{1}] = qr(Xs);
    [Q{2}, R{2}] = qr(Xd);
end
