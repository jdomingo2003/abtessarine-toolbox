% =========================================================================
% TEST: Numerical Accuracy of the Cholesky and QR Factorizations
% =========================================================================
% Description:
%   This script evaluates the accuracy in floating-point arithmetic of the
%   Cholesky and QR factorizations implemented in the abtessarine toolbox
%   (Appendices A and B of the paper), for both signs of alpha and for
%   well-conditioned and ill-conditioned matrices.
%
%   For each case, the following quantities are reported:
%     - Cholesky: relative reconstruction error ||X - L*L'||_F / ||X||_F
%     - QR:       relative reconstruction error ||X - Q*R||_F / ||X||_F
%                 and unitarity error ||Q'*Q - I||_F / sqrt(n)
%   where ||.||_F is the Frobenius norm over the four real components
%   A, B, C and D (toolbox function norm(X, 'fro')), and ' denotes the
%   Hermitian transpose of the toolbox.
%
% Construction of the test matrices:
%   The test matrices are built from their branches in the idempotent
%   (transform) domain, so that the condition number of each branch can
%   be controlled. A diagonal (alpha,beta)-tessarine matrix D is defined
%   from prescribed positive diagonal values in each branch, and
%       X_chol = Q * D * Q'   (Hermitian positive definite)
%       X_qr   = Q * D * W'   (general square matrix)
%   where Q and W are unitary (alpha,beta)-tessarine matrices obtained
%   from the QR factorization of random matrices. In the ill-conditioned
%   case, the values of one branch are logarithmically spaced between 1
%   and 1e-12 (condition number 1e12 in that branch), while the remaining
%   branches are well conditioned (condition number 10).
%
% Output:
%   A table of errors and branch condition numbers. Results are saved to
%   'factorization_accuracy_results.mat'.
% =========================================================================

clear; clc;
rng(2026);                                   % Fixed seed for reproducibility

disp('===================================================================');
disp('   [CHOLESKY AND QR FACTORIZATIONS: NUMERICAL ACCURACY TEST]       ');
disp('===================================================================');

params = [ -1.0  1.0 ;                       % alpha < 0 (two complex branches)
            2.0  3.0 ];                      % alpha > 0 (four real branches)
sizes  = [256, 1024];
kappa_ill = 1e12;                            % Condition number of the ill-conditioned branch
kappa_wc  = 10;                              % Condition number of the remaining branches
cases  = {'well-conditioned', 'ill-conditioned'};

fprintf('\n%-6s %-5s %-5s %-17s | %-11s | %-11s %-11s | %-s\n', 'alpha', 'beta', 'n', ...
        'case', 'Chol: rec.', 'QR: rec.', 'QR: unit.', 'branch condition numbers');
fprintf('%s\n', repmat('-', 1, 112));

results = struct([]);
for p_idx = 1:size(params,1)
    alpha = params(p_idx,1);  beta = params(p_idx,2);
    setabtessarine(alpha, beta);
    Mt = transform_matrix(alpha, beta);

    for n = sizes
        Zn = zeros(n);
        % Unitary matrices from the QR factorization of random matrices
        [Q, ~] = qr(abtessarine(randn(n), randn(n), randn(n), randn(n)));
        [W, ~] = qr(abtessarine(randn(n), randn(n), randn(n), randn(n)));

        for c_idx = 1:2
            % --- Prescribed positive diagonal values in each branch ---
            h = cell(1,4);
            for l = 1:4
                h{l} = logspace(0, -log10(kappa_wc), n).';
            end
            if c_idx == 2
                h{1} = logspace(0, -log10(kappa_ill), n).';
            end
            if alpha < 0
                % Branches 2 and 4 are the complex conjugates of 1 and 3
                h{2} = h{1};  h{4} = h{3};
            end
            D = branches_to_tessarine(h, Mt, n);

            % --- Cholesky factorization ---
            X = Q * D * Q';
            X = hermitian_part(X, alpha);        % Remove rounding asymmetries
            L = chol(X, 'lower');
            e_chol = norm(X - L*L', 'fro') / norm(X, 'fro');
            kap = branch_condition(X, Mt, alpha);

            % --- QR factorization ---
            Y = Q * D * W';
            [Qy, Ry] = qr(Y);
            e_qr  = norm(Y - Qy*Ry, 'fro') / norm(Y, 'fro');
            e_uni = norm(Qy'*Qy - abteye(n), 'fro') / sqrt(n);

            fprintf('%-6.1f %-5.1f %-5d %-17s | %11.2e | %11.2e %11.2e | %s\n', ...
                alpha, beta, n, cases{c_idx}, e_chol, e_qr, e_uni, ...
                sprintf('%8.1e ', kap));

            results(end+1).alpha = alpha;            %#ok<SAGROW>
            results(end).beta    = beta;
            results(end).n       = n;
            results(end).case    = cases{c_idx};
            results(end).e_chol  = e_chol;
            results(end).e_qr    = e_qr;
            results(end).e_unit  = e_uni;
            results(end).branch_cond = kap;
        end
    end
end

save('factorization_accuracy_results.mat', 'results');
fprintf('\n-> Results saved to factorization_accuracy_results.mat\n');


% =========================================================================
% Local functions
% =========================================================================
function Mt = transform_matrix(alpha, beta)
% Transform from the components (A,B,C,D) to the four branches
% (see Remark 1 of the paper).
    if alpha > 0
        g = sqrt(alpha);
    else
        g = sqrt(-alpha) * 1i;
    end
    Mt = kron([1 sqrt(beta); 1 -sqrt(beta)], [1 g; 1 -g]);
end

function D = branches_to_tessarine(h, Mt, n)
% Diagonal (alpha,beta)-tessarine matrix with prescribed branch values.
    comp = real(Mt \ [h{1}.'; h{2}.'; h{3}.'; h{4}.']);
    D = abtessarine(diag(comp(1,:)), diag(comp(2,:)), diag(comp(3,:)), diag(comp(4,:)));
    assert(size(D.A,1) == n);
end

function X = hermitian_part(X, alpha)
% Hermitian part (X + X')/2 with the symmetry conditions required by chol.
    X.A = (X.A + X.A.') / 2;
    X.C = (X.C + X.C.') / 2;
    if alpha > 0
        X.B = (X.B + X.B.') / 2;  X.D = (X.D + X.D.') / 2;
    else
        X.B = (X.B - X.B.') / 2;  X.D = (X.D - X.D.') / 2;
    end
end

function kap = branch_condition(X, Mt, alpha)
% 2-norm condition numbers of the independent branches of X.
    comp = {X.A, X.B, X.C, X.D};
    if alpha > 0, idx = 1:4; else, idx = [1 3]; end
    kap = zeros(1, numel(idx));
    for t = 1:numel(idx)
        l = idx(t);
        Xl = Mt(l,1)*comp{1} + Mt(l,2)*comp{2} + Mt(l,3)*comp{3} + Mt(l,4)*comp{4};
        kap(t) = cond(Xl);
    end
end
