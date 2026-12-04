function C = tableToUiCell(T)
% tableToUiCell — table → cell для uitable (только numeric, logical, char).
    if isempty(T) || width(T) == 0
        C = cell(0, max(1, width(T)));
        return;
    end
    n = height(T);
    m = width(T);
    C = cell(n, m);
    vars = T.Properties.VariableNames;
    for j = 1:m
        col = T.(vars{j});
        for i = 1:n
            if istable(col)
                C{i, j} = '';
            elseif iscell(col)
                C{i, j} = scalarValue(col{i});
            else
                C{i, j} = scalarValue(col(i));
            end
        end
    end
end

function v = scalarValue(x)
    if isempty(x)
        v = '';
        return;
    end
    if iscell(x)
        if numel(x) == 1
            v = scalarValue(x{1});
        else
            v = char(string(x));
        end
        return;
    end
    if isstring(x)
        if ismissing(x) || strlength(x) == 0
            v = '';
        else
            v = char(x);
        end
        return;
    end
    if ischar(x)
        v = x;
        return;
    end
    if iscategorical(x)
        if ismissing(x)
            v = '';
        else
            v = char(string(x));
        end
        return;
    end
    if islogical(x)
        v = logical(x);
        return;
    end
    if isnumeric(x)
        if isscalar(x) && isnan(x)
            v = NaN;
        else
            v = double(x);
        end
        return;
    end
    if isdatetime(x) || isduration(x)
        v = char(string(x));
        return;
    end
    try
        v = char(string(x));
    catch
        v = '';
    end
end