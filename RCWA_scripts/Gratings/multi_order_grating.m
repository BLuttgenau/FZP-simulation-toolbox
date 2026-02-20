%% RETICOLO V10 - Multi-Order Grating Example
% This example produces multiple diffraction orders

clear; close all;
addpath(genpath('reticolo_allege_v10'));
retio;

% Parameters chosen for multiple orders
lambda = 2.5;     % nm - soft X-ray
period = 50;      % nm - small period for multiple orders
height = 10;      % nm
n_mat = 0.85 + 0.08i;  % Metal
duty = 0.4;       % 40% duty cycle

% Key: λ/d = 0.050 allows orders -20 to 20

% Structure
nn = 41;  % Many Fourier orders needed
groove_width = period * duty;
textures = {1, {[-groove_width/2, groove_width/2], [n_mat, 1, n_mat]}, n_mat};
profile = {[0, height, 0], [1, 2, 3]};

% Calculate
parm = res0;
parm.res1.trace = 0;
theta_inc = 30;  % degrees from normal
k_parallel = sin(theta_inc * pi/180);

aa = res1(lambda, period, textures, nn, k_parallel, parm);
result = res2(aa, profile, parm);

% Display all orders
orders = result.inc_top_reflected.order;
effs = result.inc_top_reflected.efficiency;

fprintf('Diffraction orders:\n');
fprintf('Order | Efficiency\n');
fprintf('------|----------\n');
for i = 1:length(orders)
    if effs(i) > 1e-6
        fprintf(' %3d  |  %.4f%%\n', orders(i), effs(i)*100);
    end
end

% Plot
bar(orders, effs*100);
xlabel('Diffraction Order');
ylabel('Efficiency (%)')
title(sprintf('λ/d = %.3f, θ = %.0f°', lambda/period, theta_inc));
grid on;

retio;
