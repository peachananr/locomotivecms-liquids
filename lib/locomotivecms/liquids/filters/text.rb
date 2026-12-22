module LocomotiveCMS
  module Liquids
    module Filters
      module Text # :nodoc:
        def handleize(input, divider = '-')
          input.to_str.gsub(%r{[ \_\-\/]}, divider).downcase
        end

        def url_encode(input)
          require "cgi"
          ERB::Util.url_encode(input)
        end

        def utf_encode(input)
          input.unicode_normalize(:nfkd).encode('ASCII', replace: '')
        end

        def capitalize_all(input)
          input.split(' ').map(&:capitalize).join(' ')
        end

        def regex_escape(input)
          Regexp.escape(input)
        end

        def sanitize_this(input, t = "", att = "")
          
          ts = t.to_s.split(",")
          atts = att.to_s.split(",")

          ActionController::Base.helpers.sanitize(input, :tags=> ts, :attributes => atts).to_s

        end
        def normalize(input)
          require "i18n"
          I18n.transliterate(input).downcase
        end
        
        
        def get_html_attr(input, css = 'img', att = 'src')
          require 'nokogiri'
          html = Nokogiri.HTML(input)
          e = html.at_css(css)
          e[att].to_s
        end

        def no_ad_before_summary(input)
          return input unless input.to_s.include?('itinerary-summary-wrapper')

          require 'nokogiri'
          doc = Nokogiri::HTML(input)
          summary = doc.at_css(".itinerary-summary-wrapper")
          previous = summary&.previous_element
          return input unless previous && previous['class'] == 'intro-close'

          summary.add_next_sibling(previous)
          doc.at_css('body').inner_html
        end

        def add_blocks(input, p_limit = 5)
          require 'nokogiri'
          doc = input.is_a?(Nokogiri::HTML::Document) ? input : Nokogiri::HTML(input)
          # The legacy Pinterest slot now holds the PDF offer.
          if (slot = doc.at_css('#pinterest'))
            doc.at_css('.table-of-contents-wrapper')&.add_child(slot)
          end
          doc.search('p.temp').remove

          # Clone lightweight nodes instead of parsing a fragment for every ad boundary.
          opening = doc.create_element('div', 'class' => 'new-intro-open')
          closing = doc.create_element('div', 'class' => 'new-intro-close')
          counter = 0
          limit = 2
          inside_div = false
          skip_next = false

          doc.css('body > *').each do |p_tag|
            if skip_next == true
              skip_next = false
              next
            end

            # Opening Block
            if counter == 0 and inside_div == false
              p_tag.add_previous_sibling(opening.dup)
              inside_div = true

            # Skip headers
            elsif p_tag.name == "h2" or p_tag.name == "h3" or p_tag.name == "h4"
              next

            # If reach limit, close Block
            elsif counter == p_limit
              if (p_tag.name != "p" && p_tag["class"].to_s.include?("-block")) || p_tag.at_css(".lightbox-full, .image-block")
                next
              end

              following = p_tag.next_element
              if following && following["class"].to_s.include?("readmore-block")
                following.add_next_sibling(closing.dup)
                skip_next = true
              else
                p_tag.add_next_sibling(closing.dup)
              end

              counter = 0
              limit = 2
              inside_div = false
              next
            end
            if limit != 0 && p_tag.text.strip.length.between?(1, 199)
              limit = limit - 1
            else
              counter = counter + 1
            end

            # If reach  the end of the page, close Block
            if p_tag.next_element.nil? and inside_div == true
              p_tag.add_next_sibling(closing.dup)
              counter = 0
              limit = 2
              inside_div = false
            end
          end

          doc.css("body").inner_html.gsub('<div class="new-intro-open"></div>','<div class="content-block">').gsub('<div class="new-intro-close"></div>','</div>')
        end

        def limit_ads(input, freq = '3', limit = '50', placeholder = '<div class="content_hint"></div>' )
          require 'nokogiri'
          html = Nokogiri.HTML(input)
          if html.xpath("//body/p[text()]").length > 150
            spread = html.xpath("//body/p[text()]").length.to_i/limit
            spread = spread.floor
          else
            spread = freq
          end
          html.xpath("//body/p[text()]").each_with_index do |i, index|
            if (index + 1) % spread == 0
              if i.next_element and !i.next_element['class'].nil? and i.next_element['class'].include? "readmore"
                i.next_element.add_next_sibling(placeholder)
              else
                i.add_next_sibling(placeholder)
              end
              #i.replace i.to_s.gsub("</p>", "</p>#{placeholder}")
            end
          end
          
          #el = html.css(".itinerary-summary-wrapper")

          #if el.size > 0
             #if html.css(".itinerary-summary-wrapper .last-minute-section").size > 0
            #  html.at_css(".itinerary-summary-wrapper .last-minute-section").add_previous_sibling(placeholder)
            #end
            #el.first.add_next_sibling(placeholder.gsub('content_hint', 'content_hint'))
            
          #  items = el.first.css(".ps-row")
          #  if items.size == 4 or items.size > 5
              #midpoint = (items.size / 2.0).ceil
          #    ad_placeholder = '<div class="ads"><div class="content_hint"></div></div>'
          #    items[3].add_next_sibling(ad_placeholder)
              #if items.size == 10 or items.size > 13
              #  #midpoint = (items.size / 2.0).ceil
              #  ad_placeholder = '<div class="ads"><div class="content_hint"></div></div>'
              #  items[9].add_next_sibling(ad_placeholder)
              #end
          #  else
          #    el.first.add_next_sibling(placeholder.gsub('content_hint', 'content_hint'))
          #  end
          #end
          
          #html.css(".itinerary-summary").each_with_index do |i, index|
          #  if (index + 1) % spread == 0
          #    i.replace i.to_s.gsub("</p>", "</p>#{placeholder}")
          #  end
          #end
          

          html.css("body").inner_html
        end

        def rss_optimize(input, freq = '2')
          require 'nokogiri'
          require 'htmlcompressor'
          doc = Nokogiri.HTML(input)
          doc.xpath('.//@data-placeholder').remove
          doc.xpath('.//*[not(self::img)]/@src').remove
          doc.css('img[data-original]').each do |image|
            image['src'] = image['data-original']
            image.remove_attribute('data-original')
          end
          doc.xpath('.//@srcset').remove
          doc.xpath('.//@data-size').remove
          doc.xpath('.//@sizes').remove
          doc.xpath('.//@style').remove
          doc.xpath('.//@class').remove
          doc.xpath('.//@data-srcset').remove
          doc.search('#table-of-contents').remove
          doc.search('a').each do |i|
            if !i["href"].nil? and !i["href"].include? "http" and !i["href"].include? "data:"
              i["href"] = "https://www.bucketlistly.blog#{i["href"]}"
            end
          end
          text = ""
          doc.css("body > p").take(5).each do |i|
            text = "#{text}#{i.to_s}"
          end

          compressor = HtmlCompressor::Compressor.new

          compressor.compress(text)
        end
        def no_timestamp(input)
          if input and input.include? "?" and !input.include? "="
            input.split('?')[0]
          end
        end

        def post_img_in_sitemap(input)
          require 'nokogiri'
          html = Nokogiri.HTML(input)
          tags = ""

          #if html.css('.itinerary img').size > 0
          #  html.css('.itinerary img').each do |i|
          #    tags = "#{tags}\n<image:image>\n<image:loc>#{i['data-original'] || i['src']}</image:loc>\n</image:image>"
          #  end
          #end

          #if html.css('h3').size > 0
          #  html.css('h3').each do |i|
          #    if i.next_element.css("img").size > 0
          #      img = i.next_element.css("img").first
          #      tags = "#{tags}\n<image:image>\n<image:loc>#{img['data-original']}</image:loc>\n</image:image>"
          #    end
          #  end
          #end
          if html.css('.lightbox-full img, .itinerary img, .image-block img').size > 0
            html.css('.lightbox-full img, .itinerary img, .image-block img').each do |i|

              tags = "#{tags}\n<image:image>\n<image:loc>#{i['data-original'] || i['src']}</image:loc>\n</image:image>"
            end
          end

          return tags
        end


        def pre_about_metadata(input)
          return "" if input.blank? # Safety first
          require 'nokogiri'
          html = Nokogiri.HTML(input)

          table_items_string = ""
          # Ensure we only target the specific summary table
          summary_rows = html.css('.post-summary tr')
          
          summary_rows.each do |row|
            cols = row.css('td, th')
            next unless cols.size >= 2 # Use next instead of nesting if
            
            label = cols[0].text.strip.gsub(':', '').gsub('"', '\"')
            value = cols[1].text.strip.gsub('"', '\"')
                  
            table_items_string << "{
              \"@type\": \"PropertyValue\",
              \"name\": \"#{label}\",
              \"value\": \"#{value}\"
            },"
          end

          return "" if table_items_string.empty?

          table_json_string = "{
            \"@type\": \"Table\",
            \"name\": \"Quick Summary\",
            \"hasPart\": [#{table_items_string.chomp(',')}]
          }"            
          
          return "\"subjectOf\": #{table_json_string},"
        end
        
        def about_metadata(input, title, desc, slug, location, type_of_post, extra)
          require 'nokogiri'
          html = Nokogiri.HTML(input)

          subject_line = ""
          if extra != ""
            subject_line = extra
          end

          if type_of_post == "things to do"
            if html.css(".product-summary.itinerary-summary:not(.day-to-day)").size == 1
              list = html.css(".product-summary.itinerary-summary:not(.day-to-day) .ps-row:not(:empty)")
              list_count = list.size
              list_items = ""

              list.each_with_index do |i, index| 
                l_name = i.at_css(".ps-title").text.sub(/\b\d+\.\s*/, '').strip
                image = i.at_css(".ps-image img")
                l_image = image["data-original"] || image["src"]
                l_image_full = ""
                if !l_image.include? "data:image/svg+xml;base6"
                  l_image_full = "\"image\": \"#{l_image}\","
                end
                
                l_pos = index + 1
                anchor = i["href"].gsub("https://www.bucketlistly.blog/posts/#{slug}","")
                l_url = "https://www.bucketlistly.blog/posts/#{slug}#{anchor}"

                target_id = anchor.delete('#')
                section_element = html.at_css("##{target_id}")
                info_box = html.xpath("//*[@id='#{target_id}']/following::ul[contains(@class, 'key-info-box')]").first
                l_location_text = ""
                l_map_url = ""
                if info_box
                  # Use .xpath for the LI to be case-insensitive and ignore emojis/whitespace
                  location_li = info_box.at_xpath(".//li[contains(., 'Location')]")

                  if location_li
                    map_link = location_li.at_css("a")
                    if map_link
                      l_map_url = map_link['href']
                      # Strip out "[Map Link]" and any trailing/leading whitespace
                      l_location_text = map_link.text.gsub(/\[.*?\]/, "").strip
                    end
                  end
                end
                # Build the TouristAttraction item
                item_details = "
                  \"item\": {
                    \"@type\": \"TouristAttraction\",
                    \"name\": \"#{l_location_text.gsub('"', '\"')}\",
                    #{l_image_full}
                    \"url\": \"#{l_url}\",
                    \"address\": \"#{l_location_text.gsub('"', '\"')}\",
                    \"hasMap\": \"#{l_map_url}\"
                  },"

                list_items << "{
                  \"@type\": \"ListItem\",
                  \"position\": #{l_pos},
                  #{item_details}
                  \"name\": \"#{l_name.gsub('"', '\"')}\",
                  #{l_image_full}                
                  \"url\": \"#{l_url}\"
                  },"
              end

              if list_items != ""
                list_final = "[#{list_items.chomp(',')}]"
                result = "\"mainEntity\": 
                {
                  \"@context\": \"https://schema.org\",
                  \"@type\": \"ItemList\",
                  \"name\": \"#{title.gsub('"', '\"')}\",
                  \"description\": \"#{desc.gsub('"', '\"')}\",
                  \"itemListOrder\": \"https://schema.org/ItemListOrderAscending\",
                  \"numberOfItems\": \"#{list_count}\",
                  #{subject_line}
                  \"itemListElement\": #{list_final}
                }
                ,"

                return result
              end
            end  
          elsif type_of_post == "itinerary"
            if html.css(".post-summary.day-to-day").size == 1
              list = html.css(".post-summary.day-to-day tr:not(:empty)")
              list_count = list.size
              
              list_items = ""

              list.each_with_index do |i, index| 
                l_pos = index + 1
                l_name = "#{i.css("th,td")[0].text.strip} #{i.css("th,td")[1].text.sub(/\b\d+\.\s*/, '').strip}"
                l_url = "https://www.bucketlistly.blog/posts/#{slug}#{i.at_css("td a")["href"].gsub("https://www.bucketlistly.blog/posts/#{slug}","")}"
                link_id = i.at_css("td a")["href"].gsub("https://www.bucketlistly.blog/posts/#{slug}","")                
                desc_node = html.css("#{link_id} ~ p").find { |p| p.text.strip.length > 0 }
                l_desc = desc_node ? desc_node.text.strip : ""


                list_items << "{
                  \"@type\": \"ListItem\",
                  \"position\": #{l_pos},
                  \"item\": {
                    \"@type\": \"Place\",
                    \"name\": \"#{l_name}\",
                    \"url\": \"#{l_url}\",
                    \"description\": \"#{l_desc.gsub('"','\"')}\"
                  }
                },"
              end

              if list_items != ""
                list_final = "{
                  \"@type\": \"ItemList\",
                  \"numberOfItems\": \"#{list_count}\",
                  \"itemListElement\": [#{list_items.chomp(',')}]
                }
                "
                result = "\"mainEntity\": 
                  {
                    \"@type\": \"Trip\",
                    \"name\": \"#{title.gsub('"', '\"')}\",
                    \"description\": \"#{desc.gsub('"', '\"')}\",
                    #{subject_line}
                    \"itinerary\": #{list_final}
                  },"

                return result
              end
            end
          end
        end

        def generate_structured_data(input)
          return "" unless input.to_s.include?("pros-n-cons")

          require 'nokogiri'
          html = Nokogiri.HTML(input)
          result = ""

          reviews = html.css('.pros-n-cons')
          if reviews.size == 1
            i = reviews.first
            product_name = i.parent.previous_element.at_css('a').text
            pros = i.css('.pros li')
            pros_result = ""
            pros.each_with_index do |j, index|
              pros_result << "{
                \"@type\": \"ListItem\",
                \"position\": #{index + 1},
                \"name\": \"#{j.text}\"
              },"
            end

            cons = i.css('.cons li')
            cons_result = ""
            cons.each_with_index do |j, index|
              cons_result << "{
                \"@type\": \"ListItem\",
                \"position\": #{index + 1},
                \"name\": \"#{j.text}\"
              },"
            end

            result = "<script type=\"application/ld+json\">
              {
                \"@context\": \"https://schema.org\",
                \"@type\": \"Product\",
                \"name\": \"#{product_name}\",
                \"review\": {
                  \"@type\": \"Review\",
                  \"name\": \"#{product_name} review\",
                  \"author\": {
                    \"@type\": \"Person\",
                    \"name\": \"Pete Rojwongsuriya\"
                  },
                  \"positiveNotes\": {
                    \"@type\": \"ItemList\",
                    \"itemListElement\": [
                      #{pros_result.chomp(",")}
                    ]
                  },
                  \"negativeNotes\": {
                    \"@type\": \"ItemList\",
                    \"itemListElement\": [
                      #{cons_result.chomp(",")}
                    ]
                  }
                }
              }
            </script>"
          end

          result
        end

        def list_tour_hotel(input)
          return input unless input.to_s.include?('hotel-list') && input.include?('tripple') &&
                              input.include?('accommodation') && input.include?('product-summary')

          require 'nokogiri'
          require 'cgi'
          html = Nokogiri.HTML(input)
          populate_hotels(html)
          html.at_css("body").inner_html
        end

        def populate_hotels(html)
          require 'cgi'
          placeholder = html.at_css('.hotel-list')
          return unless placeholder

          boxes = html.css('.product-summary.accommodation.tripple')
          return unless boxes.size == 1

          box = boxes.first
          autopick = !box.at_css('.editor-choice')
          hotel_list = ""
          box.css('a').each do |a|
            ext = ""
            if autopick == true and a.at_css(".ps-title").text.downcase.strip.include? "mid-range"
              ext = '<span class="editor-choice">👍 Top Pick</span>'
            end
            if autopick == false and a.css(".editor-choice").size > 0
              ext = '<span class="editor-choice">👍 Top Pick</span>'
            end
            hotel_name = a.at_css(".ps-name").text.strip
            short_name = hotel_name.truncate(45, separator: ' ', omission: '…')

            new_hotel = "<li><a href=\"#{a['href']}\" target=\"_blank\" rel=\"nofollow noopener\" title=\"#{CGI.escapeHTML(hotel_name)}\">#{CGI.escapeHTML(short_name)}</a> (#{a.at_css('.ps-title').text.strip}) #{ext}</li>"
            hotel_list << new_hotel
          end
          placeholder.replace("<ol class='hotel-list-loaded item-list'>#{hotel_list}</ol>")
        end
        private :populate_hotels

        def pdf_render(input)
          require 'nokogiri'
          html = Nokogiri.HTML(input)
          if html.css('.product-summary.accommodation').size > 0
            html.css('.product-summary.accommodation a').each do |a|
              new_a = "<a class='btn btn-primary' style='display: block;background: linear-gradient(to bottom, #ffc300 0%, #ff9000 100%);color: #000;' href='#{a["href"]}' rel='#{a["rel"]}' target='#{a["target"]}'>#{a.at_css(".ps-price span").inner_html}</a>"

              a.at_css(".ps-price span").replace(new_a)

              new_e = "<div style='display: contents;color: inherit;background: 0 0;'>#{a.inner_html}</div>"
              a.replace(new_e)
            end
          end

          amzn_links = html.css('a[href*="amzn.to"]')

          # Replace each link with its text content
          amzn_links.each do |link|
            link.replace("<strong>#{link.text}</strong>")
          end

          html.css("body").inner_html.gsub(/[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}]/, '')
        end


        # Omit block_limit for destinations and print. Article renders reuse the
        # same document for dynamic slots, hotel recommendations and ad boundaries.
        def remove_placeholder_img(input, block_limit = nil, tours = nil, video_markup = nil, esims = nil, activities = nil, insurance_markup = nil)
  require 'nokogiri'
  html = Nokogiri.HTML(input)

  summaries = input.include?('itinerary-summary') ? html.css('.product-summary.itinerary-summary') : []
  unless summaries.empty?
    summaries.each do |i|
      rows = []
      row_count = 0
      summary_elements = html.xpath('.//@*[starts-with(name(), "data-summary-")]/..').uniq

      if summary_elements.any?
        summary_elements.each do |el|
          el.attributes.each do |name, attr|
            next unless name.start_with?('data-summary-')

            raw_label = name.sub('data-summary-', '').gsub('-', ' ')
            label = raw_label.capitalize
            th_class = "th-#{raw_label.parameterize}"

            emoji = case raw_label.downcase
                    when /when to visit/
                      "🌤️ "
                    when /getting around/
                      "🏃‍♂️ "
                    else
                      ""
                    end

            value_text = attr.value
            element_id = el['id'] || el.text.to_s.parameterize

            rows << "<tr><th class=\"#{th_class}\">#{emoji}#{label}:</th><td><a href=\"##{element_id}\">#{value_text}</a></td></tr>"
          end
        end
      end

      if i.css(".editor-choice").size > 0
        summary_table = ""
        fix_required = "false"
        added_editor_choices = 0

        # CHANGED: Allow up to 5 Editor's Choice rows.
        max_editor_choices = 5
        added_regular_choices = 0
        extra_choice_pattern = /i['’]d skip|mixed feelings/i

        priority_order = [
          /Must Visit/i,
          /Must See/i,
          /Must Do/i,
          /Hidden Gem/i,
        ]

        sorted_editor_choices = i.css(".editor-choice").to_a.sort_by.with_index do |choice, idx|
          if choice.text.match?(extra_choice_pattern)
            p_idx = 1000
          else
            p_idx = priority_order.index { |pattern| choice.text =~ pattern } || 999
          end

          [p_idx, idx]
        end

        used_titles = []

        sorted_editor_choices.each do |i|
          extra_choice = i.text.match?(extra_choice_pattern)

          next if !extra_choice && added_regular_choices >= max_editor_choices

          id_el = i.xpath('ancestor::a').first["href"]
          target_el = html.at_css(id_el)

          if target_el
            fix_required = "true"
            label = i.text
            th_class = "th-#{label.parameterize}"

            fallback_title = i.parent.at_css(".ps-title").text.sub(/\b\d+\.\s*/, '').strip
            display_title = fallback_title

            if label.parameterize == "must-do"
              display_title = i.parent.at_css(".ps-title").text.sub(/\b\d+\.\s*/, '').strip
            else
              next_el = target_el.next_element

              if next_el && next_el.classes.include?("key-info-wrapper")
                loc_li = next_el.css(".key-info-box li").find do |li|
                  li.text.include?("Location:")
                end

                if loc_li
                  raw_loc = if loc_li.at_css("a")
                              loc_li.at_css("a").text
                            else
                              loc_li.text.sub(/.*Location:\s*/i, "")
                            end

                  clean_loc = raw_loc.sub(/\[\s*Map Link\s*\]/i, "").strip

                  if !clean_loc.empty? && !used_titles.include?(clean_loc)
                    display_title = clean_loc
                  end
                end
              end
            end

            used_titles << display_title
            value = "<a href='#{id_el}'>#{display_title}</a>"

            summary_table << "<tr><th class=\"#{th_class}\">#{label}:</th><td>#{value}</td></tr>"
            row_count += 1
            added_editor_choices += 1
            added_regular_choices += 1 unless extra_choice

            iduplicate = i.dup
            iduplicate["aria-hidden"] = "true"
            target_el.add_child(" #{iduplicate.to_html}")
          end
        end

        # CHANGED: Generate the summary whenever at least one choice was added.
        if added_editor_choices > 0
          hotel_added = 0

          # CHANGED: Hotels and data-summary rows only fill summaries
          # with fewer than 4 Editor's Choices, up to 4 total rows.
          if added_editor_choices < 4
            if html.css('.accommodation-button').size == 1
              if html.css('.accommodation-block .editor-choice').size > 0
                hotel = html.css('.accommodation-block .editor-choice').xpath('ancestor::a').first
              else
                hotel = html.css('.accommodation-block .accommodation-button a')[1]
              end

              # CHANGED: Guard against missing hotel markup.
              hotel_name_node = hotel&.at_css(".ps-name")

              if hotel && hotel["href"] && hotel_name_node
                hotel_link = hotel["href"]
                hotel_name = hotel_name_node.text

                summary_table << "<tr><th class=\"th-place-to-stay\">🛌 Place to Stay:</th><td><a href='#{hotel_link}' target='_blank' rel='external noopener'>#{hotel_name}</a></td></tr>"
                row_count += 1
                hotel_added = 1
              end
            end

            remaining_slots = [4 - added_editor_choices - hotel_added, 0].max

            if rows.any? && remaining_slots > 0
              selected_rows = rows.take(remaining_slots)
              summary_table << selected_rows.join("\n")
              row_count += selected_rows.size
            end
          end

          # CHANGED: Removed the empty <tr> previously added for odd row counts.

          summary_table_html = "<div class=\"post-summary-wrapper\"><table aria-label=\"Too Long; Didn't Read Section\" class=\"post-summary things-to-do-summary\"><tbody>#{summary_table}</tbody></table></div>"

          if html.at_css(".itinerary")
            html.at_css(".itinerary").add_next_sibling(summary_table_html)
          else
            html.at_css(".itinerary-summary-wrapper").add_previous_sibling(summary_table_html)
          end
        end
      end
    end
  end

  require 'set'

  markers = input.include?('insurance') ? html.css('#insurance') : []

  unless markers.empty?
    affiliate_start = Process.clock_gettime(Process::CLOCK_MONOTONIC)

    markers.remove

    insurance = '<div id="insurance"></div>'

    # ============================================
    # Remove itinerary summary and TOC entry
    # ============================================

    html.css(".itinerary-summary-wrapper").each do |summary|
      id = summary.at_css("h2")&.[]("id").to_s.downcase

      unless id.empty?
        link = html.css(".toc-list .toc-l1 a[href]").find do |a|
          a["href"].split("#", 2)[1].to_s.downcase == id
        end

        link&.ancestors(".toc-l1")&.first&.remove
      end

      summary.remove
    end

    # ============================================
    # Remove unused and hidden elements
    # ============================================

    html.css(".post-summary-wrapper.hide, article p.temp, .btn-wrap.hide, .viator-extra.hide").remove

    # ============================================
    # Add Top Pick badge to accommodation
    # ============================================

    html.css(".product-summary.accommodation").each do |box|
      next if box.at_css(".editor-choice")

      box.at_css(".ps-tripple-row a:nth-child(2) .ps-image")&.add_child(
        '<span class="editor-choice">👍 Top Pick</span>'
      )
    end

    # ============================================
    # Affiliate box placement settings
    # ============================================

    minimum_words = 250
    maximum_words = 450
    minimum_progress = 0.0

    # Scope to editorial content
    body = html.at_css("article .post_body") ||
          html.at_css(".post_body") ||
          html.at_css("article") ||
          html

    # ============================================
    # Check only editorial nodes and their ancestors. Cache shared containers
    # instead of running a separate full-document query per exclusion.
    # ============================================
    excluded_classes = %w[table-of-contents-wrapper toc-list post-summary-wrapper
                          product-summary readmore-block tips-block btn-wrap
                          viator-extra hide temp last-minute-section].to_set
    excluded_tags = %w[aside nav footer figure].to_set
    excluded = { body => false }
    excluded_node = lambda do |node|
      next false unless node
      next excluded[node] if excluded.key?(node)

      excluded[node] = excluded_tags.include?(node.name) || node.key?('hidden') ||
        node['class'].to_s.split.any? { |name| excluded_classes.include?(name) } ||
        excluded_node.call(node.parent)
    end

    # ============================================
    # Count words and identify potential placements
    # ============================================

    total_words = 0
    candidates = []
    last_paragraph = nil
    seen_heading = false

    body.css("p, h2, h3, .table-of-contents-wrapper").each do |node|

      # Never allow placement before the TOC
      if node["class"].to_s.split.include?("table-of-contents-wrapper")
        candidates.clear
        last_paragraph = nil
        next
      end

      next if excluded_node.call(node)

      if node.name == "p"

        # Count each paragraph only once
        count = node.text.scan(
          /[[:alnum:]]+(?:['’-][[:alnum:]]+)*/
        ).size

        total_words += count

        # Remember the last non-empty paragraph
        last_paragraph = count > 0 ? node : nil

      else

        # Only consider headings after completed paragraphs
        if seen_heading &&
          total_words >= minimum_words &&
          last_paragraph &&
          node.previous_element == last_paragraph

          candidates << [total_words, node, last_paragraph]
        end

        seen_heading = true
        last_paragraph = nil

      end
    end

    # ============================================
    # Select the first suitable placement
    # ============================================

    target_words = (total_words * minimum_progress).ceil.clamp(
      minimum_words,
      maximum_words
    )

    inserted_at = nil

    candidates.each do |word_position, heading, paragraph|

      # Require minimum article progress
      next if word_position < target_words

      # Protect image-text combinations
      next if paragraph.at_css(
        "img, picture, figure, video, iframe"
      )

      # Insert before the next section
      heading.add_previous_sibling(insurance)

      inserted_at = word_position

      # Only insert once
      break
    end

    # ============================================
    # Performance monitoring
    # ============================================

    affiliate_duration = (
      Process.clock_gettime(Process::CLOCK_MONOTONIC) - affiliate_start
    ) * 1000

    Rails.logger.info(
      "[AffiliateBox] " \
      "duration=#{affiliate_duration.round(2)}ms " \
      "words=#{total_words} " \
      "position=#{inserted_at || 'skipped'} " \
      "candidates=#{candidates.size}"
    )
  end

  # Mark only the first eligible map link in each paragraph.
  ignored_map_classes = %w[itinerary lightbox-full image-block video-block iframe-block]
  html.css('p:has(a[href*="goo.gl"],a[href*="g.page"],a[href*="google.com/maps"])').each do |paragraph|
    link = paragraph.xpath('.//a[contains(@href,"goo.gl") or contains(@href,"g.page") or contains(@href,"google.com/maps")]').find do |candidate|
      (candidate['class'].to_s.split & ignored_map_classes).empty?
    end
    link['class'] = "first-of-type #{link['class']}" if link
  end

  # Remove packing section.
  if (packing_div = html.at_css('#packing'))
    header_node = packing_div.previous_element

    if header_node && header_node.name.match?(/^h[1-6]$/i)
      header_id = header_node['id']

      if header_id
        toc_link = html.at_css("a[href='##{header_id}']")

        if toc_link && toc_link.parent.name == 'li'
          toc_link.parent.remove
        end
      end

      header_node.remove
    end

    packing_div.remove
  end

  # Remove self-referencing further reading entries.
  current_slug = html.at_css('.post-slug')&.text.to_s.strip

  unless current_slug.empty?
    current_path = "/posts/#{current_slug}"

    html.css('.further_reading li').each do |li|
      link = li.at_css('a[href]')
      next unless link

      href = link['href'].to_s.strip
      href = href.sub(/\Ahttps?:\/\/(?:www\.)?bucketlistly\.blog(?=\/)/i, '')
      href = href.split(/[?#]/).first.to_s.sub(/\/$/, '')

      li.remove if href == current_path
    end
  end
  # Add aside to further reading.
  header = html.at_css('h2[id^="further-reading"]')

  if header
    aside = Nokogiri::XML::Node.new('aside', html)
    header.add_previous_sibling(aside)
    current_node = header

    while current_node
      next_node = current_node.next_sibling
      break if next_node && next_node.name.match?(/^h[1-2]$/i)

      aside.add_child(current_node)
      current_node = next_node
    end
  end

  # Turn TOC into nav.
  toc_wrapper = html.at_css('div.table-of-contents-wrapper')

  if toc_wrapper
    nav_node = Nokogiri::XML::Node.new('nav', html)

    toc_wrapper.attributes.each do |name, attr|
      nav_node[name] = attr.value
    end

    nav_node.children = toc_wrapper.children
    toc_wrapper.replace(nav_node)
  end

  # Minimize further reading links.
  header = html.at_css('h2[id^="further-reading"]')

  if header
    ul = header.next_element

    while ul && ul.name != 'ul'
      ul = ul.next_element
    end

    if ul && ul.name == 'ul'
      list_items = ul.css('li')
      footer_pattern = /For more articles about|Looking for more travel guides for/i

      footer_index = list_items.find_index do |li|
        li.text.strip.match?(footer_pattern)
      end

      if footer_index
        standard_links = list_items[0...footer_index]
        footer_links = list_items[footer_index..-1]
      else
        standard_links = list_items
        footer_links = []
      end

      if standard_links.length > 20
        to_remove = standard_links[12..-1]
        to_remove.each(&:remove)
      end
    end
  end

  if (join_activity_div = html.at_css('#join-activity'))
    activity_block = join_activity_div.ancestors('.activity-block').first

    if activity_block
      header_node = activity_block.at_css('h1, h2, h3, h4, h5, h6')

      if header_node && header_node['id']
        header_id = header_node['id']
        toc_link = html.at_css("a[href='##{header_id}']")

        if toc_link && toc_link.parent.name == 'li'
          toc_link.parent.remove
        end
      else
        html.css('.toc-text').each do |span|
          if span.text.match?(/More .* Activities/i)
            span.ancestors('li').first&.remove
          end
        end
      end

      activity_block.remove
    end
  end

  activity_blocks = input.include?('activity-block') ? html.css('.activity-block') : []
  activity = activity_blocks.first if activity_blocks.size == 1
  accommodation_blocks = input.include?('accommodation-block') ? html.css('.accommodation-block:not(.dont-move)') : []
  if activity || accommodation_blocks.size == 1
    slug = html.at_css('.post-slug')&.text.to_s.downcase
    attraction_guide = slug.include?('things-to-do') || slug.include?('itinerary') ||
                       slug.include?('experiences-i-think-are-worth-it')
  end

 if accommodation_blocks.size == 1
  el = accommodation_blocks.first
  accommodation_heading = el.at_css('h2')
  accommodation_id = accommodation_heading&.[]('id')

  itinerary = html.css('h2[id]').find do |heading|
    heading['id'].match?(/\Amy-\d+-day-.+-itinerary\z/i)
  end

  summary = itinerary&.at_xpath(
    'following-sibling::*[contains(concat(" ", normalize-space(@class), " "), " itinerary-summary-wrapper ")][1]'
  )

  attraction_selector = "body h2[id*='things-to-do'] ~ h3:nth-of-type(2), h2[id*='experiences-i-think-are-worth-it'] ~ h3:nth-of-type(2)"

  move_toc = lambda do |target_id|
    if accommodation_id && target_id && html.at_css('.toc-list')
      accommodation_link = html.at_css(
        ".toc-list .toc-l1 > a[href='##{accommodation_id}']"
      )

      target_link = html.at_css(
        ".toc-list .toc-l1 > a[href='##{target_id}']"
      )

      if accommodation_link && target_link
        target_link.parent.add_next_sibling(accommodation_link.parent)
      end
    end
  end

  # Merged Things to Do + Itinerary guides
  # Move accommodation after the itinerary, before Quick Summary
  if itinerary
    if summary
      summary.add_previous_sibling(el)
      move_toc.call(itinerary['id'])
    end

  # Traditional Things to Do guides
  # Move accommodation after the first attraction
  elsif attraction_guide && (attraction = html.at_css(attraction_selector)) &&
        html.css('.product-summary.accommodation').size == 1

    attraction.add_previous_sibling(el)

    accommodation_heading.name = 'h4' if accommodation_heading

  # Activity-based guides
  elsif activity && (heading = activity.at_css('h2'))
    activity.add_next_sibling(el)
    move_toc.call(heading['id'])

  # Video-based guides
  elsif (videos = html.css('.video-block-wrapper')).size == 1 &&
        (heading = videos.first.at_css('h2'))
    videos.first.add_next_sibling(el)
    move_toc.call(heading['id'])
  end
end

  if activity && attraction_guide
    fourth = html.at_css("body h2[id*='things-to-do'] ~ h3:nth-of-type(4), h2[id*='experiences-i-think-are-worth-it'] ~ h3:nth-of-type(4)")
    if fourth && (heading = activity.at_css('h2'))
      heading.name = 'h4'
      heading.attribute_nodes.each { |attr| attr.remove unless attr.name == 'id' }
      heading.content = 'Tours & Tickets You Might Like'
      fourth.add_previous_sibling(activity)
    end
  end

  toc_wrapper = html.at_css('.table-of-contents-wrapper')
  first_h2 = html.at_css('h2')

  unless html.at_css('.video-block .mediavine-vid')
    video = '<div id="watch-this"></div>'

    if toc_wrapper
      toc_wrapper.add_previous_sibling(video)
    elsif first_h2
      first_h2.add_previous_sibling(video)
    end
  end

  # Wrap everything from the start of body through the TOC.
  if toc_wrapper
    body = html.at_css('body')
    nodes_to_wrap = []

    body.children.each do |node|
      nodes_to_wrap << node
      break if node == toc_wrapper
    end

    if nodes_to_wrap.include?(toc_wrapper)
      wrapper = Nokogiri::XML::Node.new('div', html)
      nodes_to_wrap.first.add_previous_sibling(wrapper)
      nodes_to_wrap.each { |node| wrapper.add_child(node) }
    end
  end

  h2_elements = html.css('h2')
  unless h2_elements.empty?
    h3_counter = 1

    h2_elements.each do |h2|
      edit = false

      if h2.text.strip.match?(/^\d(?!.*itinerary)/i) or h2.text.strip.match?(/^(?![0-9])(?!.*\bmap\b)(?=.*(?:things to do|experiences i think are worth it|what to eat|best places to)).*$/i)
        edit = true
      else
        if h2.text.downcase.include? "things to do" or h2.text.downcase.include? "experiences i think are worth it"
          edit = true
        end
      end

      if edit == true
        next_element = h2.next_element

        while next_element && next_element.name != 'h2'
          if next_element.name == 'h3'
            if !next_element.text.match?(/^\d+\./)
              next_element.inner_html = "#{h3_counter}. #{next_element.inner_html.strip}"
              h3_counter += 1
            end
          end

          next_element = next_element.next_element
        end

        h3_counter = 1
      end
    end

    if (header_placeholder = html.at_css('.header-placeholder.hide'))
      h2_counter = 1

      html.css('h2').each do |h2|
        unless h2.text.downcase.match?(/activities|further reading|travel video/)
          unless h2.text.match?(/^\d+\./)
            h2.inner_html = "#{h2_counter}. #{h2.inner_html.strip}"
            h2_counter += 1
          end
        end
      end

      header_placeholder.remove
    end
  end

  if (post_summary = html.at_css('.post-summary'))
    post_summary.before('<h3>Quick Summary</h3>')
  end

  if post_summary && input.include?('day-to-day') && html.at_css('.post-summary.day-to-day')
    if html.css('.post-summary.day-to-day td:contains("Day "), .post-summary.day-to-day th:contains("Day ")').size > 0
      headings = html.css('h3').to_a
      html.css('.post-summary.day-to-day tr:not(:empty)').each do |a|
        label = a.at_css("th:first-child, td:first-child").text.strip
        name = a.at_css("td:last-child").text.strip

        matching_h3 = headings.find { |heading| heading.text.include?(name) }

        if matching_h3 && !matching_h3.text.match(/Day (\d+)/i)
          matching_h3.inner_html = "#{label.gsub("☀️ ", "").gsub("-", " - ")} #{matching_h3.inner_html}"
        end
      end
    end
  end

  if html.css('div.product-summary:not(.accommodation):not(.itinerary-summary)').size > 0
    product_summaries = html.css('.product-summary:not(.accommodation):not(.itinerary-summary)')

    product_summaries.each do |product_summary|
      table = Nokogiri::XML::Node.new('table', html)
      product_summary.attributes.each { |name, value| table[name] = value.value }

      links = product_summary.css('a')
      new_link = Nokogiri::XML::Node.new('a', html)
      new_link.inner_html = "Check Price"

      links.each do |link|
        tr = Nokogiri::XML::Node.new('tr', html)
        tr["class"] = "ps-row"

        link.attributes.each { |name, value| new_link[name] = value.value }
        new_link["class"] = "btn btn-primary"

        link.at_css(".btn.btn-primary").replace(new_link)

        l = "<a href=\"#{new_link["href"]}\" target=\"#{new_link["target"]}\" rel=\"#{new_link["rel"]}\">"

        link.css(".ps-image, .ps-names").each do |i|
          i.inner_html = "#{l}#{i.inner_html}</a>"
        end

        col_md_divs = link.css('div.col-md')

        col_md_divs.each do |div|
          td = Nokogiri::XML::Node.new('td', html)
          div.attributes.each { |name, value| td[name] = value.value }
          td.inner_html = div.inner_html
          tr.add_child(td)
        end

        table.add_child(tr)
      end

      small_links = table.css('span.small-link')
      unless small_links.empty?
        small_links.each do |i|
          begin
            new_element = "<a class=\"small-link\" href=\"#{i["data-href"]}\" target=\"_blank\">#{i.inner_html}</a>"

            if i["class"].include? "learn-more"
              new_element = "<a class=\"small-link learn-more\" href=\"#{i["data-href"]}\">#{i.inner_html}</a>"
            end

            i.replace(new_element)
          rescue
          end
        end
      end

      table.prepend_child("<thead><tr class=\"ps-row\"><th class=\"col-md hidden-xs\">Image</th><th class=\"col-md\">Product</th><th class=\"col-md hidden-xs\">Features</th><th class=\"col-md hidden-xs\"></th></tr></thead>")
      product_summary.replace(table)
    end
  end

  html.css('img.lazy, img.native-load, img[data-original], img[data-srcset]').each do |i|
    classes = i['class'].to_s.split
    sized = classes.include?('native-sized') || (!classes.include?('native-load') && i['src'].to_s.include?('assets.bucketlistly.blog'))
    if i.key?('data-original') || i.key?('data-srcset')
      %w[original srcset].each do |key|
        value = i["data-#{key}"].to_s
        i.remove_attribute("data-#{key}")
        i[key == 'original' ? 'src' : 'srcset'] = value unless value.empty?
      end
    end
    unless classes.include?('native-load') && !classes.include?('lazy') && !sized
      i['class'] = ((classes - %w[lazy native-sized]) | ['native-load']).join(' ')
    end
    i['loading'] ||= 'lazy'
    i['decoding'] ||= 'async'

    parent = i.parent
    if parent.name == 'a'
      classes = parent['class'].to_s
      parent['aria-label'] = 'View larger image' if classes.include?('lightbox')
      parent['aria-label'] = 'View itinerary on Google Maps' if classes.include?('itinerary')
      parent['aria-label'] = 'Play video' if classes.include?('click-to-play')
      parent['aria-label'] = 'Navigate to external site' if classes.include?('image-block')
    end

    next if parent['class'].to_s.split.include?('img-wrapper')
    if sized && parent.name != 'picture' && i['width'].to_f > 0 && i['height'].to_f > 0
      padding_top = (i['height'].to_f / i['width'].to_f) * 100
      extra_class = ""

      if !i["class"].nil? and i["class"].include? "dark"
        extra_class = "dark"
      end

      if i["height"].to_f > i["width"].to_f
        extra_class = "portrait #{extra_class}"
      end

      # Move the existing image node instead of serializing and reparsing it.
      wrapper = html.create_element('span', 'class' => "img-wrapper loading #{extra_class}")
      wrapper.add_child(html.create_element('i', 'class' => 'img-sizer', 'style' => "padding-top: #{padding_top}%;"))
      i.add_previous_sibling(wrapper)
      wrapper.add_child(i)
    else
      parent['class'] = (parent['class'].to_s.split | ['loading']).join(' ')
    end
  end

  html.css('a.lightbox-full[href]').each do |lightbox|
    lightbox.name = 'span'
    lightbox['data-lightbox-src'] = lightbox['href']
    lightbox.remove_attribute('href')
    lightbox.remove_attribute('data-google-interstitial')
    lightbox['role'] = 'button'
    lightbox['tabindex'] = '0'
    lightbox['aria-label'] ||= 'View larger image'
  end

  html.css('picture source[data-srcset]').each do |i|
    i["srcset"] = i["data-srcset"]
    i.remove_attribute("data-srcset")
  end

  html.css('a[href*="#"]').each do |link|
    link["data-google-interstitial"] = "false"
  end

  return html.css("body").inner_html unless block_limit

  # These slots can be generated or relocated during editorial processing.
  slots = { 'watch-this' => video_markup, 'esims' => esims,
            'join-activity' => activities, 'insurance' => insurance_markup }
  html.css('div#watch-this:empty, div#esims:empty, div#join-activity:empty, div#insurance:empty').each do |slot|
    markup = slots[slot['id']].to_s
    markup.empty? ? slot.remove : slot.replace(markup)
  end

  # Keep the intro and itinerary summary together before counting ad boundaries.
  if input.include?('intro-close')
    summary = html.at_css('.itinerary-summary-wrapper')
    previous = summary&.previous_element
    summary.add_next_sibling(previous) if previous && previous['class'] == 'intro-close'
    markers = html.css('div.intro-open, div.intro-close')
    pairs = markers.each_slice(2).to_a
    if pairs.all? { |first, last| last && first['class'] == 'intro-open' && last['class'] == 'intro-close' && first.parent == last.parent }
      pairs.each do |opening, closing|
        opening.remove_attribute('class')
        opening.add_child(opening.next_sibling) until opening.next_sibling == closing
        closing.remove
      end
    else
      # Some old intros cross the TOC wrapper. Preserve legacy HTML nesting repair.
      markup = html.at_css('body').inner_html.gsub('<div class="intro-open"></div>', '<div>')
                   .gsub('<div class="intro-close"></div>', '</div>')
      html = Nokogiri.HTML(markup)
    end
  end
  populate_hotels(html) if input.include?('hotel-list') || slots.values.any? { |value| value.to_s.include?('hotel-list') }
  html.css('div.tour-list:empty').each do |slot|
    tours.to_s.empty? ? slot.remove : slot.replace(tours.to_s)
  end
  add_blocks(html, block_limit)
end

        def convert_to_article(input)
          require 'nokogiri'
          html = Nokogiri.HTML(input)

          if html.css('.video-block .mediavine-vid').size == 0
            video = '<div id="watch-this"></div>'
            if html.css(".table-of-contents-wrapper").size > 0
              html.at_css(".table-of-contents-wrapper").add_previous_sibling(video)
            elsif html.css("h2").size > 0
              html.at_css("h2").add_previous_sibling(video)
            end
          end

          #if html.css('.table-of-contents-wrapper').size > 0
          #  html.css('.table-of-contents-wrapper').first.inner_html = "#{html.css('.table-of-contents-wrapper').first.inner_html}-xxx"
          #  string = html.css('body').first.to_s
          #  string.gsub!("<body>", "<body><div>")
          #  string.gsub!("-xxx</div>", "</div></div>")
          #  html = Nokogiri.HTML(string)
          #end

          

          html.css('img.lazy, img.native-load').each do |i|

            if !i.parent.nil? and i.parent.name == "a"
              if !i.parent.attributes["class"].nil? and i.parent.attributes["class"].value.include? "lightbox"
                i.parent["aria-label"] = "View larger image"
              end
              if !i.parent.attributes["class"].nil? and i.parent.attributes["class"].value.include? "itinerary"
                i.parent["aria-label"] = "View itinerary on Google Maps"
              end
              if !i.parent.attributes["class"].nil? and i.parent.attributes["class"].value.include? "click-to-play"
                i.parent["aria-label"] = "Play video"
              end
              if !i.parent.attributes["class"].nil? and i.parent.attributes["class"].value.include? "image-block"
                i.parent["aria-label"] = "Navigate to external site"
              end
            end

            if i['data-original'] && !i['data-original'].empty?
              i['src'] = i['data-original']
              i.remove_attribute('data-original')
            end
            i['class'] = ((i['class'].split - ['lazy']) | ['native-load']).join(' ')
            i['loading'] ||= 'lazy'
            i['decoding'] ||= 'async'
            if i['width'].to_f > 0 && i['height'].to_f > 0 && i['src'].to_s.include?('assets.bucketlistly.blog')
              i['style'] = "aspect-ratio:#{i['width']}/#{i['height']};"
            end
          end
          html.css('img[data-srcset], picture source[data-srcset]').each do |source|
            source['srcset'] = source['data-srcset']
            source.remove_attribute('data-srcset')
          end

          html.css("body").inner_html
        end

        def squish(input)
          input.gsub("\n", ' ').squeeze(' ')
        end
      end
    end
  end
end
