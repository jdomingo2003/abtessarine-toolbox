function [alpha, beta] = getabtessarine()
% GETABTESSARINE Retrieves the global alpha and beta parameters.
%
%   [ALPHA, BETA] = getabtessarine() returns the current topological 
%   parameters defining the alpha-beta tessarine algebra space. These 
%   parameters are stored globally and used internally by the toolbox 
%   to perform correct isomorphic mappings.
%
%   Outputs:
%       ALPHA - Real scalar parameter (alpha ~= 0).
%       BETA  - Positive real scalar parameter (beta > 0).
%
%   Example:
%       [a, b] = getabtessarine();
%       fprintf('Current algebra: alpha = %g, beta = %g\n', a, b);
%
%   Note:
%       If the environment has not been initialized prior to calling this 
%       function, it will throw an 'abtessarine:NotConfigured' error.
%
%   See also setabtessarine, abtessarine.    
    
    alpha = getappdata(0, 'Tessarine_Alpha');
    beta  = getappdata(0, 'Tessarine_Beta');
    
    if isempty(alpha) || isempty(beta)
        error('abtessarine:NotConfigured', ...
              'Parameters not set. Run setabtessarine(alpha, beta) first.');
    end
end