require "ripper"

module ImportBoundaries
  module_function

  def violations(source, layer:)
    tree = Ripper.sexp(source)
    return ["invalid Ruby source"] unless tree

    imports(tree).filter_map do |name, argument|
      path = literal(argument)
      next "dynamic #{name}" unless path
      next if allowed?(name, path, layer)

      "#{name} #{path}"
    end
  end

  def imports(node)
    return [] unless node.is_a?(Array)

    case node[0]
    when :command
      return [[node.dig(1, 1), node.dig(2, 1, 0)]] if import_name?(node.dig(1, 1))
    when :command_call
      return [[node.dig(3, 1), node.dig(4, 1, 0)]] if import_name?(node.dig(3, 1))
    when :method_add_arg
      call = node[1]
      name = call[0] == :fcall ? call.dig(1, 1) : call[0] == :call ? call.dig(3, 1) : nil
      if import_name?(name)
        args = node[2]
        args = args[1] if args&.first == :arg_paren
        return [[name, args&.dig(1, 0)]]
      end
    end

    node.flat_map { |child| imports(child) }
  end

  def import_name?(name)
    %w[require require_relative].include?(name)
  end

  def literal(node)
    return unless node&.first == :string_literal

    content = node[1]
    return unless content&.first == :string_content && content.length == 2
    return unless content[1]&.first == :@tstring_content

    content[1][1]
  end

  def allowed?(name, path, layer)
    case layer
    when :domain
      (name == "require" && path == "bigdecimal") ||
        (name == "require_relative" && !path.start_with?("/") && !path.split("/").include?(".."))
    when :use_cases
      !path.match?(%r{(?:\A|/)(?:brapi_provider|telegram_provider)(?:\.rb)?\z})
    else
      raise ArgumentError, "Unknown architecture layer"
    end
  end
end
