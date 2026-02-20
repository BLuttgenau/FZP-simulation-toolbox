function plot_grating_structure()
    % Plots the grating profile
    period = 1000;
    blaze_angle = 2.5;
    antiblaze_angle = 30;
    
    tan_blaze = tand(blaze_angle);
    tan_antiblaze = tand(antiblaze_angle);
    groove_depth = period * (tan_blaze * tan_antiblaze) / (tan_blaze + tan_antiblaze);
    w_blaze = groove_depth / tan_blaze;
    
    n_periods = 3;
x = [];
    y = [];
    
    for i = 0:n_periods-1
        x_start = i * period;
        x = [x, x_start, x_start + w_blaze, x_start + period];
        y = [y, 0, -groove_depth, 0];
    end
    
    hold on;
    % Plot grating profile
    plot(x, y, 'k-', 'LineWidth', 2);
    
    % Fill gold region
    for i = 0:n_periods-1
        x_start = i * period;
        x_fill = [x_start, x_start + w_blaze, x_start + period, x_start + period, x_start];
        y_fill = [0, -groove_depth, 0, -groove_depth*1.5, -groove_depth*1.5];
        fill(x_fill, y_fill, [1, 0.843, 0], 'FaceAlpha', 0.7, 'EdgeColor', 'none');
    end
    
    % Add substrate
    fill([0, n_periods*period, n_periods*period, 0], ...
         [-groove_depth*1.5, -groove_depth*1.5, -groove_depth*2, -groove_depth*2], ...
         [0.7, 0.7, 0.7], 'EdgeColor', 'none');
    
    % Add incident beam arrow from RIGHT
    arrow_x = n_periods*period + 200;
    arrow_y = 50;
    grazing = 82;
    quiver(arrow_x, arrow_y, -150*cosd(grazing), -150*sind(grazing), 0, ...
           'LineWidth', 2, 'Color', 'r', 'MaxHeadSize', 0.8);
    text(arrow_x, arrow_y+30, sprintf('%.0f° grazing', grazing), ...
         'Color', 'r', 'FontSize', 11, 'HorizontalAlignment', 'center');
    
    xlabel('Position (nm)');
    ylabel('Depth (nm)');
    title(sprintf('Blazed Grating Profile\nPeriod: %.0f nm, Depth: %.1f nm, Blaze: %.1f°, Anti-blaze: %.1f°', ...
                  period, groove_depth, blaze_angle, antiblaze_angle));
    grid on;
    axis equal;
    xlim([-100, n_periods*period + 300]);
    ylim([-groove_depth*2, 100]);
    hold off;
end