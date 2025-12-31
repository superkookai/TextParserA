//
//  main.swift
//  TextParserA
//
//  Created by Weerawut on 31/12/2568 BE.
//

import Foundation
import NaturalLanguage
import ArgumentParser

@main
struct App: ParsableCommand, Decodable {
    @Argument(help: "The text you want to analyze")
    var input: [String]
    
    @Flag(name: .shortAndLong, help: "Show all options")
    var everything: Bool = false
    
    @Flag(name: .shortAndLong, help: "Show detect language")
    var detectLanguage: Bool = false
    
    @Flag(name: .shortAndLong, help: "Print how positive or negative input is")
    var sentimentAnalysis: Bool = false
    
    @Flag(name: .shortAndLong, help: "Show stem form of each word of input")
    var lemmatize: Bool = false
    
    @Flag(name: .shortAndLong, help: "Print alternative words for each word of input")
    var alternatives: Bool = false
    
//    @Flag(name: .shortAndLong, help: "Print names of people, places, and organizations of input")
//    var names: Bool = false
    
    @Option(name: .shortAndLong, help: "Select an entity [all, org, person, place] to show")
    var chooseEntity: String = ""
    
    @Option(name: .shortAndLong, help: "The maximum number of alternatives suggest to show")
    var maximumAlternatives = 10
    
    static var configuration: CommandConfiguration {
        CommandConfiguration(commandName: "analyze", abstract: "Analyzes input text using a range of Natural Language capabilities")
    }
    
    var detectedLanguage: NLLanguage = .english
    
    mutating func run() {
        if everything == true {
            detectLanguage = true
            sentimentAnalysis = true
            lemmatize = true
            alternatives = true
            chooseEntity = "all"
        }
        
        let text = input.joined(separator: " ")
        print(text)
        print()
        
        if detectLanguage {
            self.detectedLanguage = NLLanguageRecognizer.dominantLanguage(for: text) ?? .undetermined
            print("Detected language: \(detectedLanguage.rawValue)")
            print()
        }
        
        if sentimentAnalysis {
            let sentiment = self.sentiment(for: text)
            print("Sentiment Score: \(sentiment)")
            print()
        }
        
        if let choosed = ["all", "org", "person", "place"].first(where: { $0 == chooseEntity }) {
            print("Found the following entities:")
            let entities = self.entities(for: text, chooseEntity: choosed)
            for entity in entities {
                print("\t", entity)
            }
            print()
        }
        
        lazy var lemmas = self.lemmatize(for: text)
        
        if lemmatize {
            print("Found the following lemma:")
            print("\t", lemmas.formatted(.list(type: .and)))
            print()
        }
        
        if alternatives {
            print("Found the following alternatives:")
            
            for word in lemmas {
                let embeddings = self.embeddings(for: word)
                let noAlternatives = embeddings.isEmpty
                print("\(word):\t", noAlternatives ? "No alternatives" : embeddings.formatted(.list(type: .and)), "\n")
            }
        }
    }
    
    //Sentiment score between -1 and 1
    func sentiment(for string: String) -> Double {
        let tagger = NLTagger(tagSchemes: [.sentimentScore])
        tagger.string = string
        let (sentiment, _) = tagger.tag(at: string.startIndex, unit: .paragraph, scheme: .sentimentScore)
        return Double(sentiment?.rawValue ?? "0") ?? 0
    }
    
    //Similar words with distance
    func embeddings(for word: String) -> [String] {
        var results = [String]()
        if let embedding = NLEmbedding.wordEmbedding(for: detectedLanguage) {
            let similarWords = embedding.neighbors(for: word, maximumCount: maximumAlternatives)
            results = similarWords.map({ "\"\($0.0)\" has a distance of \($0.1)" })
        }
        return results
    }
    
    //Lemmatization
    func lemmatize(for string: String) -> [String] {
        let tagger = NLTagger(tagSchemes: [.lemma])
        tagger.string = string
        var results = [String]()
        
        tagger.enumerateTags(in: string.startIndex..<string.endIndex, unit: .word, scheme: .lemma) { tag, range in
            let stemForm = tag?.rawValue ?? String(string[range]).trimmingCharacters(in: .whitespaces)
            if stemForm.isEmpty == false {
                results.append(stemForm)
            }
            return true
        }
        
        return results
    }
    
    //Detect Entities
    func entities(for string: String, chooseEntity: String = "all") -> [String] {
        let tagger = NLTagger(tagSchemes: [.nameType])
        tagger.string = string
        var results = [String]()
        
        tagger.enumerateTags(in: string.startIndex..<string.endIndex, unit: .word, scheme: .nameType, options: .joinNames) { tag, range in
            guard let tag else { return true }
            let match = String(string[range])
            
            if chooseEntity == "all" {
                switch tag {
                case .organizationName: results.append("Organization: \(match)")
                case .personalName: results.append("Person: \(match)")
                case .placeName: results.append("Place: \(match)")
                default: break
                }
            } else if chooseEntity == "org" {
                switch tag {
                case .organizationName: results.append("Organization: \(match)")
                default: break
                }
            } else if chooseEntity == "person" {
                switch tag {
                case .personalName: results.append("Person: \(match)")
                default: break
                }
            }  else if chooseEntity == "place" {
                switch tag {
                case .placeName: results.append("Place: \(match)")
                default: break
                }
            }
            
            return true
        }
        
        return results
    }
}

extension NLLanguage: @retroactive Decodable {
    
}
