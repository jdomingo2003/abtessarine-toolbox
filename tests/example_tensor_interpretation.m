% =========================================================================
% EXAMPLE: Tensor Interpretation of the (alpha,beta)-Tessarine Matrix Algebra
% =========================================================================
% Description:
%   This script numerically verifies the tensor interpretation of the
%   (alpha,beta)-tessarine matrix algebra. An M x N (alpha,beta)-tessarine
%   matrix X = A + B*i + C*j + D*k is identified with the real third-order
%   tensor of size M x N x 4 whose frontal slices are A, B, C and D.
%
% Key Mathematical Concept:
%   The idempotent decoupling used by the toolbox is equivalent to applying
%   the invertible transform
%
%       Mt = [1  sqrt(beta); 1 -sqrt(beta)]  (Kronecker)  [1 gamma; 1 -gamma],
%
%   with gamma = sqrt(alpha) if alpha > 0 and gamma = sqrt(|alpha|)*1i if
%   alpha < 0, along the third mode of the tensor. In the transform domain,
%   the tessarine product reduces to independent slice-wise products, which
%   is the tensor-tensor star_M-product of Kernfeld, Kilmer and Aeron
%   (Linear Algebra Appl. 485 (2015) 545-570).
%
% Verified Properties:
%   1) The tessarine product X*Y (computed in mtimes.m directly from the
%      multiplication table of the algebra) coincides with the star_M-product.
%   2) The Hermitian transpose X' coincides with the slice-wise conjugate
%      transpose in the transform domain.
%   3) The SVD returned by the toolbox is the star_M-SVD: X = U*S*V',
%      U'*U = I, V'*V = I, and the transformed slices of S contain the
%      singular values of the transformed slices of X.
%   4) The QR factorization returned by the toolbox is the star_M-QR:
%      X = Q*R, Q'*Q = I, and the transformed slices of R are upper
%      triangular.
%
%   All errors are relative Frobenius norms of the associated real
%   third-order tensors (computed over the four components A, B, C, D).
% =========================================================================

clear; clc;
rng(2026);                        % Fixed seed for reproducibility

params = [  2.0  3.0 ;            % alpha > 0  (four real branches)
           -1.0  1.5 ];           % alpha < 0  (two complex branches)
M = 300;  N = 200;  P = 250;      % X is M x N, Y is N x P

fprintf('%-8s %-6s | %-10s %-10s | %-10s %-10s %-10s %-10s | %-10s %-10s %-10s\n', ...
    'alpha','beta','prod','transp','svd rec','U''U-I','V''V-I','sing.val', ...
    'qr rec','Q''Q-I','tril(R)');
fprintf('%s\n', repmat('-',1,122));

for c = 1:size(params,1)
    alpha = params(c,1);  beta = params(c,2);
    setabtessarine(alpha, beta);
    Mt = transform_matrix(alpha, beta);

    X = abtessarine(randn(M,N), randn(M,N), randn(M,N), randn(M,N));
    Y = abtessarine(randn(N,P), randn(N,P), randn(N,P), randn(N,P));

    % ---------------------------------------------------------------------
    % 1. Product: tessarine product vs. star_M-product
    % ---------------------------------------------------------------------
    Z  = X * Y;
    Xh = fwd(X, Mt);   Yh = fwd(Y, Mt);
    Zh = cell(1,4);
    for l = 1:4
        Zh{l} = Xh{l} * Yh{l};
    end
    Zstar   = inv_transform(Zh, Mt);
    e_prod  = tnorm(Z - Zstar) / tnorm(Z);

    % ---------------------------------------------------------------------
    % 2. Hermitian transpose vs. slice-wise conjugate transpose
    % ---------------------------------------------------------------------
    Xc  = X';
    Xch = fwd(Xc, Mt);
    num = 0;  den = 0;
    for l = 1:4
        num = num + norm(Xch{l} - Xh{l}', 'fro')^2;
        den = den + norm(Xh{l}, 'fro')^2;
    end
    e_transp = sqrt(num / den);

    % ---------------------------------------------------------------------
    % 3. SVD: reconstruction, unitarity and star_M structure
    % ---------------------------------------------------------------------
    [U, S, V] = svd(X);
    e_svd = tnorm(X - U*S*V') / tnorm(X);
    e_U   = tnorm(U'*U - teye(size(U,2))) / sqrt(size(U,2));
    e_V   = tnorm(V'*V - teye(size(V,2))) / sqrt(size(V,2));

    Sh = fwd(S, Mt);
    e_sv = 0;
    for l = 1:4
        sv_ref = svd(Xh{l});                         % Singular values of slice l
        sv_tb  = diag(Sh{l});                        % Singular values from the toolbox
        e_sv   = max(e_sv, norm(sv_tb - sv_ref) / norm(sv_ref));
    end

    % ---------------------------------------------------------------------
    % 4. QR: reconstruction, unitarity and triangular structure
    % ---------------------------------------------------------------------
    [Q, R] = qr(X);
    e_qr = tnorm(X - Q*R) / tnorm(X);
    e_Q  = tnorm(Q'*Q - teye(size(Q,2))) / sqrt(size(Q,2));
    Rh   = fwd(R, Mt);
    e_tri = 0;
    for l = 1:4
        e_tri = max(e_tri, norm(tril(Rh{l}, -1), 'fro') / norm(Rh{l}, 'fro'));
    end

    fprintf('%-8.2f %-6.2f | %-10.2e %-10.2e | %-10.2e %-10.2e %-10.2e %-10.2e | %-10.2e %-10.2e %-10.2e\n', ...
        alpha, beta, e_prod, e_transp, e_svd, e_U, e_V, e_sv, e_qr, e_Q, e_tri);
end

fprintf('\nMATLAB %s\n', version);


% =========================================================================
% Local functions
% =========================================================================
function Mt = transform_matrix(alpha, beta)
% Transform along the third mode, Mt = P (Kronecker) Q.
    if alpha > 0
        g = sqrt(alpha);
    else
        g = sqrt(-alpha) * 1i;
    end
    Pm = [1  sqrt(beta); 1 -sqrt(beta)];
    Qm = [1  g; 1 -g];
    Mt = kron(Pm, Qm);
end

function Xh = fwd(X, Mt)
% Xhat = X x_3 Mt : returns the four frontal slices in the transform domain.
    comp = {X.A, X.B, X.C, X.D};
    Xh = cell(1,4);
    for l = 1:4
        Xh{l} = Mt(l,1)*comp{1} + Mt(l,2)*comp{2} + Mt(l,3)*comp{3} + Mt(l,4)*comp{4};
    end
end

function X = inv_transform(Xh, Mt)
% Inverse transform along the third mode; returns an abtessarine object.
    Mi = inv(Mt);
    comp = cell(1,4);
    for r = 1:4
        comp{r} = real(Mi(r,1)*Xh{1} + Mi(r,2)*Xh{2} + Mi(r,3)*Xh{3} + Mi(r,4)*Xh{4});
    end
    X = abtessarine(comp{1}, comp{2}, comp{3}, comp{4});
end

function n = tnorm(X)
% Frobenius norm of the real third-order tensor associated with X.
    n = sqrt(norm(X.A,'fro')^2 + norm(X.B,'fro')^2 + ...
             norm(X.C,'fro')^2 + norm(X.D,'fro')^2);
end

function I = teye(n)
% Tessarine identity matrix.
    Z = zeros(n);
    I = abtessarine(eye(n), Z, Z, Z);
end
