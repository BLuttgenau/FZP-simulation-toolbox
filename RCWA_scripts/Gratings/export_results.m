function export_results(energy_eV, efficiency_unpol, orders, filename)
    % Export results to CSV file
    
    if nargin < 4
        filename = 'grating_efficiency_results.csv';
    end
    
    fprintf('\nExporting results to %s...\n', filename);
    
    % Create header
    header = 'Energy_eV';
    for m = orders
        header = [header, sprintf(',m_%d', m)];
    end
    
    % Create data matrix
    data = [energy_eV', efficiency_unpol];
    
    % Write to file
    fid = fopen(filename, 'w');
    fprintf(fid, '%s\n', header);
    fclose(fid);
    
    dlmwrite(filename, data, '-append', 'delimiter', ',', 'precision', 6);
    
    fprintf('Results exported successfully\n');
end