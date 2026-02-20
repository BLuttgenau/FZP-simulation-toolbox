%% Simple RETICOLO V10 Grating Test
clear; close all;
addpath(genpath('reticolo_allege_v10'));
retio;

% Parameters
lambda = 2; % nm
period = 1000; % nm
height = 30; % nm
n_mat = 0.95 + 0.01i;

% Calculate
parm = res0;
textures = {1, {[-period/4, period/4], [n_mat, 1, n_mat]}, n_mat};
aa = res1(lambda, period, textures, 11, 0, parm);
result = res2(aa, {[0, height, 0], [1, 2, 3]});

% Display
orders = result.inc_top_reflected.order;
effs = result.inc_top_reflected.efficiency;
for i = 1:length(orders)
    fprintf('Order %d: %f%%\n', orders(i), effs(i)*100);
end
retio;
