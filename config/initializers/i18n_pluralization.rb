I18n::Backend::Simple.include(I18n::Backend::Pluralization)

Rails.application.config.after_initialize do
  I18n.backend.store_translations(
    :ru,
    i18n: {
      plural: {
        keys: %i[one few many other],
        rule: lambda do |number|
          mod10 = number % 10
          mod100 = number % 100

          if mod10 == 1 && mod100 != 11
            :one
          elsif mod10.between?(2, 4) && !mod100.between?(12, 14)
            :few
          elsif mod10.zero? || mod10.between?(5, 9) || mod100.between?(11, 14)
            :many
          else
            :other
          end
        end
      }
    }
  )
end
